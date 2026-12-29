/*
	One round of the objectives loop, on the server: ends the objectives that are
	over, removes the leftovers nobody is near, and starts at most one new
	objective. One per round because collecting candidates and spawning in the same frame is the
	expensive part, and nobody notices objectives arriving seconds apart.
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

private _pick = [_team] call DynOps_fnc_pickObjective;
if (_pick isEqualTo []) exitWith {
	GVAR(NextPickTime) = time + RETRY_SECONDS;
	// Only the change is logged: this may stay true for the whole mission.
	if (!GVAR(IsIdle)) then {
		GVAR(IsIdle) = true;
		INFO("No enemy-owned location is suitable for an objective, waiting for one");
	};
};
GVAR(IsIdle) = false;

_pick params ["_location", "_type"];
if ([_location, _type] call DynOps_fnc_createObjective) then {
	GVAR(PreviousType) = _type;
} else {
	GVAR(NextPickTime) = time + RETRY_SECONDS;
};
