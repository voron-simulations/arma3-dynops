/*
	Completes intel objectives for which a player has brought a flash drive into
	the delivery area, takes the drive and credits its intel points.

	Runs on the server and looks at the players from there, because clients may
	not have this mod: DynOps_fnc_deliverIntel, which a mission would call on the
	player's machine, does not exist there.

	Drives carry no trace of the laptop they came from, so each one completes the
	oldest active objective whose laptop has been hacked. Requiring the hack keeps
	a drive found elsewhere from completing an objective nobody has touched.

	Params:
		0: ARRAY of Object - the living BLUFOR players
*/
#include "script_component.hpp"

params [["_team", [], [[]]]];

private _hacked = GVAR(Objectives) select {
	(_x get "state") == "ACTIVE"
		&& { (_x get "type") == "INTEL" }
		&& { (_x get "target") getVariable [QEGVAR(intel,IsHacked), false] }
};
// Also leaves the players' other flash drives alone while none is asked for.
if (_hacked isEqualTo []) exitWith {};

private _marker = GVAR(Settings) get "deliveryMarker";
(markerSize _marker) params ["_a", "_b"];
// An icon marker has a size of about a metre, which nobody would manage to hit.
private _area = [
	markerPos _marker,
	_a max MIN_DELIVERY_SIZE,
	_b max MIN_DELIVERY_SIZE,
	markerDir _marker,
	markerShape _marker == "RECTANGLE"
];

{
	private _carrier = _x;
	{
		if (_x == INTEL_ITEM && { _hacked isNotEqualTo [] }) then {
			_carrier removeMagazineGlobal _x;
			[_hacked deleteAt 0, "SUCCEEDED"] call DynOps_fnc_endObjective;
			[west, EGVAR(intel,intelItemCosts) getOrDefault [INTEL_ITEM, 0]] call DynOps_fnc_addIntelPoints;
		};
	} forEach magazines _carrier;
} forEach (_team select { _x inArea _area });
