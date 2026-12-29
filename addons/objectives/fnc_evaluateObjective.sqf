/*
	Decides what state an objective should be in, without changing anything.
	Intel is never found complete here: DynOps_fnc_resolveDeliveries ends it.

	Params:
		0: HashMap - an objective, see DynOps_fnc_createObjective

	Returns: STRING - "ACTIVE", "SUCCEEDED" or "CANCELED"
*/
#include "script_component.hpp"

params [["_objective", createHashMap, [createHashMap]]];

private _state = _objective get "state";
if (_state != "ACTIVE") exitWith { _state };

private _target = _objective get "target";
// Deleted rather than killed, so there is no way left to complete it.
if (isNull _target) exitWith { "CANCELED" };

// Before the ownership check: taking the location by killing the target should
// count as success.
if ((_objective get "type") != "INTEL" && { !alive _target }) exitWith { "SUCCEEDED" };

private _owner = (_objective get "location") getOrDefault ["owner", ""];
if !(_owner in (GVAR(Settings) get "enemySides")) exitWith { "CANCELED" };

"ACTIVE";
