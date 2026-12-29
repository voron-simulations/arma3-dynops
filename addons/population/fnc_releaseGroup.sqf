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
// because a patrol cycles and would never get to it. Index 0 is the group's
// implicit start waypoint, which is not an order.
private _own = (waypoints _group) select { (_x select 1) > 0 && { waypointName _x == OWN_WAYPOINT_NAME } };
private _current = currentWaypoint _group;
private _next = if (_own findIf { (_x select 1) == _current } != -1) then {
	1
} else {
	1 max (_current - ({ (_x select 1) < _current } count _own))
};
// Last to first, because deleting one renumbers those after it.
reverse _own;
{ deleteWaypoint _x; } forEach _own;
// Set even if nothing was deleted: nothing documents that a leader takes up a
// waypoint it was given while stopped.
if (_next < count waypoints _group) then { _group setCurrentWaypoint [_group, _next]; };

INFO_1("Released group %1: it has orders from elsewhere",_group call BIS_fnc_netId);
