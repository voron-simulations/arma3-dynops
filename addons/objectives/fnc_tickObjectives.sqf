/*
	One round of the objectives loop, on the server: ends the objectives that are
	over, removes the leftovers nobody is near, and starts at most one new
	objective.

	Starting one takes several rounds. A location is picked, the engine preloads
	it for findEmptyPosition, and only then is something spawned. If that fails,
	the location is set aside and the next round picks another.
*/
#include "script_component.hpp"

{
	private _outcome = [_x] call DynOps_fnc_evaluateObjective;
	if (_outcome != "ACTIVE") then { [_x, _outcome] call DynOps_fnc_endObjective; };
} forEach GVAR(Objectives);

private _players = allPlayers - entities "HeadlessClient_F";
// side group, because an incapacitated player's own side reads as civilian.
private _team = _players select { alive _x && { side group _x == west } };
[_team] call DynOps_fnc_resolveDeliveries;
[_team] call DynOps_fnc_updateLaptops;

private _remaining = [];
{
	private _isGone = [_x, _players] call DynOps_fnc_cleanupObjective;
	if (!_isGone) then { _remaining pushBack _x; };
} forEach GVAR(Objectives);
GVAR(Objectives) = _remaining;

private _active = { (_x get "state") == "ACTIVE" } count GVAR(Objectives);
if (_active >= (GVAR(Settings) get "count") || { time < GVAR(NextPickTime) }) exitWith {};

// Distances are measured from the players, so there is nothing sensible to pick
// before somebody has joined.
if (_team isEqualTo []) exitWith {};

if (GVAR(Pending) isEqualTo []) then {
	private _pick = [_team] call DynOps_fnc_pickObjective;
	if (_pick isNotEqualTo []) then {
		GVAR(Pending) = _pick + [time + PRELOAD_SECONDS];
	};
};
if (GVAR(Pending) isEqualTo []) exitWith {
	GVAR(NextPickTime) = time + RETRY_SECONDS;
	// What made them fail, such as a player nearby, may be over by then.
	GVAR(FailedPositions) = [];
	// Only the change is logged: this may stay true for the whole mission.
	if (!GVAR(IsIdle)) then {
		GVAR(IsIdle) = true;
		INFO("No enemy-owned location is suitable for an objective, waiting for one");
	};
};
GVAR(Pending) params ["_location", "_type", "_deadline"];

([_location] call DynOps_fnc_locationArea) params ["_pos", "_a", "_b"];
private _isReady = _pos findEmptyPositionReady [0, sqrt ((_a * _a) + (_b * _b)) + SPAWN_SEARCH_DISTANCE];
// Past the deadline the search is tried anyway: at worst it finds nothing.
if (!_isReady && { time < _deadline }) exitWith {};
GVAR(Pending) = [];

private _isEnemyOwned = (_location getOrDefault ["owner", ""]) in (GVAR(Settings) get "enemySides");
if (_isEnemyOwned && { [_location, _type] call DynOps_fnc_createObjective }) then {
	GVAR(PreviousType) = _type;
	GVAR(FailedPositions) = [];
	GVAR(IsIdle) = false;
} else {
	// Only the first of a series, or a map without room would fill the log.
	if (GVAR(FailedPositions) isEqualTo [] && { !GVAR(IsIdle) }) then {
		WARNING_2("Could not start a %1 objective at %2, trying other locations",_type,_pos);
	};
	GVAR(FailedPositions) pushBack _pos;
};
