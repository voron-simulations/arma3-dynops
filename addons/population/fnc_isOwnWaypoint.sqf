/*
	Tells the waypoints of a populated group that DynOps is responsible for from
	those that are somebody else's order.

	Every waypoint a group has when DynOps is done with it gets this addon's
	name, and nobody else uses that name, so the name decides. The index does
	not: a controller that clears all waypoints first, the start waypoint
	included, puts its first order at index 0.

	The start waypoint is the exception, because the engine makes it and may not
	keep a name on it. DynOps_fnc_populateLocation notices that and records
	where the waypoint is instead. That is sound because Arma documents the start
	waypoint as an already completed one at the group's starting position, so it
	stays where it is, while an order at index 0 would have to lie within a metre
	of that spot to pass for it.

	Params:
		0: GROUP - a group from DynOps_population_Groups
		1: NUMBER - index of one of its waypoints
		(together, a waypoint as returned by the waypoints command)

	Returns: BOOL
*/
#include "script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_index", 0, [0]]];

if (waypointName [_group, _index] == OWN_WAYPOINT_NAME) exitWith { true };

private _start = _group getVariable [QGVAR(UnnamedStart), []];
_index == 0 && { _start isNotEqualTo [] } && { (waypointPosition [_group, 0]) distance2D _start < 1 }
