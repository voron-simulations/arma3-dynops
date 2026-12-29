/*
	Gives up DynOps' control of a populated group for good: undoes what
	DynOps_fnc_populateLocation did to keep it in place and removes the
	waypoints it placed, leaving only those somebody else added.

	The group variable dynops_population_Released is set to true, and from then
	on nothing in DynOps may give the group a task.

	Params:
		0: GROUP - a group from DynOps_population_Groups, local to this machine

	Returns: nothing
*/
#include "script_component.hpp"

params [["_group", grpNull, [grpNull]]];

_group setVariable [QGVAR(Released), true];

_group enableDynamicSimulation false;
{
	// Turning Dynamic Simulation off is not documented to wake a group that is
	// frozen at that moment.
	if (!simulationEnabled _x) then { _x enableSimulationGlobal true; };
	_x enableAI "PATH";
} forEach units _group;

if (!isNil "lambs_wp_fnc_taskGarrison") then {
	// The LAMBS garrison also fixes stances and stops the group from attacking.
	{ _x setUnitPos "AUTO"; } forEach units _group;
	_group enableAttack true;
};

// Ends doStop, for the leader as well.
units _group doFollow leader _group;

// Own waypoints are only still there if the order was appended to them. They go,
// because a patrol cycles and would never get to it. An own waypoint at index 0
// is the start waypoint and stays: without it the first order would move into
// its place, and scripts that skip the start waypoint would no longer see it.
private _own = (waypoints _group) select { (_x select 1) > 0 && { _x call DynOps_fnc_isOwnWaypoint } };
// Last to first, because deleting one renumbers those after it.
reverse _own;
{ deleteWaypoint _x; } forEach _own;

// Points the group at the first order explicitly. currentWaypoint cannot be
// relied on after others and the lines above deleted waypoints, and nothing
// documents that a leader takes up a waypoint it was given while stopped. A
// patrol that has already done part of its orders starts them again.
private _firstOrder = (waypoints _group) findIf { !(_x call DynOps_fnc_isOwnWaypoint) };
if (_firstOrder != -1) then { _group setCurrentWaypoint [_group, _firstOrder]; };

INFO_1("Released group %1: it has orders from elsewhere",_group call BIS_fnc_netId);
