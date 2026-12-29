/*
	Deletes what an ended objective left on the map, unless a player would see it
	happen. Distance is measured to the entities, not to the location, because
	surviving guards may have followed the players.

	Params:
		0: HashMap - an objective, see DynOps_fnc_createObjective
		1: ARRAY of Object - every player on the server

	Returns: BOOL - whether nothing is left, so the objective can be forgotten
*/
#include "script_component.hpp"

params [["_objective", createHashMap, [createHashMap]], ["_players", [], [[]]]];

if ((_objective get "state") == "ACTIVE") exitWith { false };

private _entities = (_objective get "entities") select { !isNull _x };
private _isWatched = _entities findIf {
	private _entity = _x;
	_players findIf { (_x distance2D _entity) < CLEANUP_DISTANCE } != -1
} != -1;
if (_isWatched) exitWith { false };

{
	private _vehicle = objectParent _x;
	if (isNull _vehicle) then { deleteVehicle _x; } else { _vehicle deleteVehicleCrew _x; };
} forEach _entities;

private _index = EGVAR(population,Groups) find (_objective get "group");
// A negative index would delete from the end of the array.
if (_index >= 0) then { EGVAR(population,Groups) deleteAt _index; };

INFO_1("Objective %1 cleaned up",_objective get "id");
true;
