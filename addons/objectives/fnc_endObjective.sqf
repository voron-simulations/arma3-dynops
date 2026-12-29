/*
	Moves an active objective to its final state and tells the players. The only
	place that writes "state", so an objective ends once and stays ended.

	Params:
		0: HashMap - an objective, see DynOps_fnc_createObjective
		1: STRING - "SUCCEEDED" or "CANCELED"
*/
#include "script_component.hpp"

params [["_objective", createHashMap, [createHashMap]], ["_outcome", "", [""]]];

if ((_objective get "state") != "ACTIVE" || { !(_outcome in ["SUCCEEDED", "CANCELED"]) }) exitWith {};

private _id = _objective get "id";
_objective set ["state", _outcome];
_objective set ["endTime", time];
if ((_objective get "type") == "INTEL") then {
	// A drive from it could only be used for some other objective.
	(_objective get "target") setVariable [QEGVAR(intel,DrivesLeft), 0, true];
};
[_id, _outcome] call BIS_fnc_taskSetState;
// Has no effect for objectives that never had a marker.
deleteMarker _id;

INFO_2("Objective %1 ended: %2",_id,_outcome);
