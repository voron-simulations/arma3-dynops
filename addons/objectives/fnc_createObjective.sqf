/*
	Runs on the server. Clients may not have this mod, so what reaches them from
	here is vanilla: the task framework, a marker, and finished texts.

	Spawns an objective, gives BLUFOR the task and records it in
	GVAR(Objectives).

	The record is the only place an objective's status is kept:
		"id" - STRING, task id and marker name
		"type" - STRING, "DESTROY", "HVT" or "INTEL"
		"location" - HashMap, the location as in DynOps_locations_Locations
		"state" - STRING, "ACTIVE", "SUCCEEDED" or "CANCELED"; changed only by
			DynOps_fnc_endObjective
		"endTime" - NUMBER, mission time it ended; missing while "ACTIVE"
		"target" - OBJECT to destroy, kill or hack
		"entities" - ARRAY of OBJECT, everything spawned, target included
		"group" - GROUP spawned, or grpNull

	Params:
		0: HashMap - the location
		1: STRING - the type

	Returns: BOOL - false if nothing could be spawned there
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]], ["_type", "", [""]]];

private _spawned = switch (_type) do {
	case "DESTROY": { [_location] call DynOps_fnc_spawnAsset };
	case "HVT": { [_location] call DynOps_fnc_spawnHvt };
	case "INTEL": { [_location] call DynOps_fnc_spawnIntel };
	default { [] };
};
if (_spawned isEqualTo []) exitWith { false };
_spawned params ["_target", "_entities", "_group"];

// PickCount grows with every attempt, so it never names two objectives.
private _id = format ["%1_%2", QUOTE(ADDON), GVAR(PickCount)];
private _objective = createHashMapFromArray [
	["id", _id],
	["type", _type],
	["location", _location],
	["state", "ACTIVE"],
	["target", _target],
	["entities", _entities],
	["group", _group]
];

if (_type != "INTEL") then {
	// Ends the objective at once: by the next check the wreck or body may have
	// been removed, which would look like a deleted target and cancel it.
	_target setVariable [QGVAR(Objective), _objective];
	_target addEventHandler ["Killed", {
		params ["_unit"];
		[_unit getVariable QGVAR(Objective), "SUCCEEDED"] call DynOps_fnc_endObjective;
	}];
};

private _place = _location getOrDefault ["name", "the marked area"];
private _texts = switch (_type) do {
	case "DESTROY": {
		private _name = getText (configOf _target >> "displayName");
		[format ["Destroy the enemy %1 at %2.", _name, _place], format ["Destroy: %1", _name], "destroy"]
	};
	case "HVT": {
		[format ["An enemy commander is in or near %1. Find and eliminate them.", _place], "Eliminate the commander", "kill"]
	};
	default {
		[format ["An enemy laptop is in or near %1. Copy its data and bring it back to base.", _place], "Retrieve intel", "intel"]
	};
};
_texts params ["_description", "_title", "_icon"];

private _destination = getPosATL _target;
if (_type != "DESTROY") then {
	// The target is somewhere in the circle, but not at its centre.
	_destination = _destination getPos [SEARCH_RADIUS * sqrt random 1, random 360];
	createMarkerLocal [_id, _destination];
	_id setMarkerShapeLocal "ELLIPSE";
	_id setMarkerSizeLocal [SEARCH_RADIUS, SEARCH_RADIUS];
	_id setMarkerBrushLocal "FDiagonal";
	// The last call is global and broadcasts the marker with all of the above.
	_id setMarkerColor "ColorRed";
};

[west, _id, [_description, _title, ""], _destination, "CREATED", -1, true, _icon] call BIS_fnc_taskCreate;
GVAR(Objectives) pushBack _objective;

INFO_3("Objective %1 created: %2 at %3",_id,_type,_location get "pos");
true;
