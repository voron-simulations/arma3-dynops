/*
	Deletes what an ended objective left on the map, and its task, unless a player
	would see it happen. Distance is measured to the entities, not to the
	location, because surviving guards may have followed the players.

	Params:
		0: HashMap - an objective, see DynOps_fnc_createObjective
		1: ARRAY of Object - every player on the server

	Returns: BOOL - whether nothing is left, so the objective can be forgotten
*/
#include "script_component.hpp"

params [["_objective", createHashMap, [createHashMap]], ["_players", [], [[]]]];

if ((_objective get "state") == "ACTIVE") exitWith { false };
// Often nobody is near when an objective ends, as with delivered intel, and the
// task would be gone before the players have read its result.
if (time < (_objective get "endTime") + TASK_RESULT_SECONDS) exitWith { false };

private _group = _objective get "group";
private _entities = (_objective get "entities") select { !isNull _x };

// Orders from outside, such as Zeus, mean somebody else is using the group now,
// so its survivors are no longer ours to delete. Nothing here gives it waypoints,
// so any besides the implicit first one is such an order. Population sets the
// variable when it stops managing a group, after which the waypoints may be gone.
private _isTakenOver = !isNull _group && {
	count waypoints _group > 1 || { _group getVariable [QEGVAR(population,Released), false] }
};
if (_isTakenOver) then { _entities = _entities select { !alive _x }; };

private _isWatched = _entities findIf {
	private _entity = _x;
	_players findIf { (_x distance2D _entity) < CLEANUP_DISTANCE } != -1
} != -1;
if (_isWatched) exitWith { false };

{
	private _vehicle = objectParent _x;
	if (isNull _vehicle) then { deleteVehicle _x; } else { _vehicle deleteVehicleCrew _x; };
} forEach _entities;

if (!_isTakenOver) then {
	private _index = EGVAR(population,Groups) find _group;
	// A negative index would delete from the end of the array.
	if (_index >= 0) then { EGVAR(population,Groups) deleteAt _index; };
};

private _id = _objective get "id";
// Otherwise every objective of the mission would stay in the task list and be
// sent to each player who joins. The last argument removes it from that queue.
[_id, west, true] call BIS_fnc_deleteTask;

INFO_1("Objective %1 cleaned up",_id);
true;
