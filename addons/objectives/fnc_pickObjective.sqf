/*
	Asks the extension for the next objective ("objectives:pick", see
	docs/objectives.md). Only facts are collected here; weighing them is done in
	Rust, where it is tested.

	Params:
		0: ARRAY of Object - the players distances are measured from, not empty

	Returns: ARRAY - [location HashMap, type String], or [] if no enemy-owned
		location is eligible
*/
#include "script_component.hpp"

params [["_team", [], [[]]]];

private _enemySides = GVAR(Settings) get "enemySides";
private _locations = EGVAR(locations,Locations) select { (_x getOrDefault ["owner", ""]) in _enemySides };
if (_locations isEqualTo []) exitWith { [] };

// Compared by position: comparing the HashMaps would compare all their contents.
private _unavailable = (GVAR(Objectives) apply { (_x get "location") get "pos" }) + GVAR(FailedPositions);

private _lines = _locations apply {
	format [
		"%1,%2,%3,%4,%5",
		_x get "class",
		parseNumber (_x getOrDefault ["isMilitary", false]),
		parseNumber (_x getOrDefault ["isAirport", false]),
		parseNumber ((_x get "pos") in _unavailable),
		floor ([_x, _team] call DynOps_fnc_distanceToLocation)
	]
};

private _allTypes = OBJECTIVE_TYPES;
private _kinds = (GVAR(Settings) get "types") apply { _allTypes find _x };

// Every attempt gets its own seed, so one that could not be spawned is not
// simply repeated.
GVAR(PickCount) = GVAR(PickCount) + 1;
private _seed = (GVAR(Settings) get "seed") + GVAR(PickCount);

private _pick = parseSimpleArray ([
	"objectives:pick",
	// find gives -1 before the first objective, which is how the extension
	// expects "none".
	[_seed, _kinds joinString ",", _allTypes find GVAR(PreviousType), _lines joinString endl]
] call DynOps_fnc_call);
if (count _pick != 2) exitWith { [] };

_pick params ["_locationIndex", "_kind"];
[_locations select _locationIndex, _allTypes select _kind];
