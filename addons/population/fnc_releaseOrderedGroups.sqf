/*
	Finds populated groups that were given an order by something other than
	DynOps (Zeus, another mod, a mission script) and releases them, so that
	garrisoned or frozen groups obey it.

	An order is recognised by a waypoint that is not DynOps' own, which works
	whether the other side replaced the waypoints or appended to them. It has to be polled: Arma has no event for an added waypoint. Orders
	that leave no waypoint, such as doMove, are not noticed.

	Runs every ORDER_CHECK_INTERVAL seconds over DynOps_population_Groups.
*/
#include "script_component.hpp"

{
	private _isOrdered = (waypoints _x) findIf { !(_x call DynOps_fnc_isOwnWaypoint) } != -1;
	if (_isOrdered) then { [_x] call DynOps_fnc_releaseGroup; };
} forEach (GVAR(Groups) select { !isNull _x && { !(_x getVariable [QGVAR(Released), false]) } });
