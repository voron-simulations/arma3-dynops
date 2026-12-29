/*
	Decides which laptops hand out a flash drive. One drive is wanted per active
	objective whose laptop has been hacked, so those laptops only offer another
	when the living players hold fewer than that, meaning one was lost. Counted
	rather than tracked, because drives look alike and players may pass them on.

	Params:
		0: ARRAY of Object - the living BLUFOR players
*/
#include "script_component.hpp"

params [["_team", [], [[]]]];

private _laptops = (GVAR(Objectives) select {
	(_x get "state") == "ACTIVE" && { (_x get "type") == "INTEL" }
}) apply { _x get "target" };
_laptops = _laptops select { _x getVariable [QEGVAR(intel,IsHacked), false] };
if (_laptops isEqualTo []) exitWith {};

private _held = 0;
{ _held = _held + ({ _x == INTEL_ITEM } count magazines _x); } forEach _team;
private _drives = parseNumber (_held < count _laptops);

{
	// Only changes are sent over the network.
	if (_x getVariable [QEGVAR(intel,DrivesLeft), 0] != _drives) then {
		_x setVariable [QEGVAR(intel,DrivesLeft), _drives, true];
	};
} forEach _laptops;
