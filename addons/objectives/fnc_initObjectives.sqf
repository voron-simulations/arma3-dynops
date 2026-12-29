/*
	Reads the mission's settings and, if objectives are enabled, starts the loop
	that keeps them coming (DynOps_fnc_tickObjectives). Server only.

	Mission variables, normally set in initServer.sqf; docs/objectives.md
	describes them:
		dynops_objectives_enabled - BOOL, default false
		dynops_objectives_count - NUMBER, default 3
		dynops_objectives_types - ARRAY of "DESTROY", "HVT", "INTEL"; default all
		dynops_objectives_enemySides - ARRAY of "EAST", "GUER"; default both
		dynops_objectives_deliveryMarker - STRING, marker intel is brought to;
			default "dynops_objectives_delivery"
		dynops_objectives_seed - NUMBER, default 0

	Publishes:
		GVAR(Objectives) - ARRAY of HashMap, oldest first: every objective that is
			active or whose leftovers are still on the map. See
			DynOps_fnc_createObjective for the keys.
*/
#include "script_component.hpp"

GVAR(Objectives) = [];

if ((missionNamespace getVariable [QGVAR(enabled), false]) isNotEqualTo true) exitWith {
	INFO("Objectives are disabled: dynops_objectives_enabled is not true");
};

// Keeps the valid entries of a list setting, so one typo does not turn off the
// rest of it.
private _readList = {
	params ["_name", "_allowed"];
	private _values = missionNamespace getVariable [_name, _allowed];
	if !(_values isEqualType []) then {
		WARNING_1("%1 must be an array, using the default",_name);
		_values = _allowed;
	};
	private _valid = (_values select { _x isEqualType "" }) apply { toUpper _x };
	_valid = _valid arrayIntersect _allowed;
	if (count _valid < count _values) then {
		WARNING_2("%1: ignoring duplicate or unknown entries, using %2",_name,_valid);
	};
	_valid
};

private _count = missionNamespace getVariable [QGVAR(count), 3];
private _seed = missionNamespace getVariable [QGVAR(seed), 0];
private _types = [QGVAR(types), OBJECTIVE_TYPES] call _readList;
private _deliveryMarker = missionNamespace getVariable [QGVAR(deliveryMarker), QGVAR(delivery)];
if ("INTEL" in _types && { allMapMarkers findIf { _x == _deliveryMarker } == -1 }) then {
	// It could be started, but never be completed.
	WARNING_1("No INTEL objectives: there is no marker '%1' to deliver to",_deliveryMarker);
	_types = _types - ["INTEL"];
};
// WEST is not allowed: objectives are given to BLUFOR.
private _enemySides = [QGVAR(enemySides), ["EAST", "GUER"]] call _readList;

if (_count < 1 || { _types isEqualTo [] } || { _enemySides isEqualTo [] }) exitWith {
	WARNING("Objectives are disabled: the settings leave no objective, type or enemy side");
};

GVAR(Settings) = createHashMapFromArray [
	["count", floor _count],
	["types", _types],
	["enemySides", _enemySides],
	["deliveryMarker", _deliveryMarker],
	// Numbers lose precision when SQF prints them for the extension, from the
	// seventh digit on. With a larger seed, consecutive picks would share one.
	["seed", (floor abs _seed) mod 100000]
];
GVAR(PickCount) = 0;
GVAR(PreviousType) = "";
GVAR(NextPickTime) = 0;
GVAR(IsIdle) = false;
// The objective being prepared: [location, type, preload deadline], or [].
GVAR(Pending) = [];
// Positions of locations where spawning failed since the last success.
GVAR(FailedPositions) = [];

[DynOps_fnc_tickObjectives, TICK_SECONDS] call CBA_fnc_addPerFrameHandler;

INFO_3("Objectives started: %1 at a time, types %2, enemy sides %3",floor _count,_types,_enemySides);
