/*
	Marks every waypoint a group has right now as DynOps' own, so that
	DynOps_fnc_releaseOrderedGroups does not take them for an order from
	elsewhere. Every group put into DynOps_population_Groups needs this, even one
	that was given no waypoints: the engine makes a start waypoint for each.

	Call it again after giving such a group more waypoints, in the same frame.

	Params:
		0: GROUP - the group

	Returns: nothing
*/
#include "script_component.hpp"

params [["_group", grpNull, [grpNull]]];

{ _x setWaypointName OWN_WAYPOINT_NAME; } forEach waypoints _group;
// See DynOps_fnc_isOwnWaypoint: without this, an engine that keeps no name for
// the start waypoint would have every group released at once.
if (waypointName [_group, 0] != OWN_WAYPOINT_NAME) then {
	_group setVariable [QGVAR(UnnamedStart), waypointPosition [_group, 0]];
};
