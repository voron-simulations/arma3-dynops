/*
	Handler for the intel addon's "delivered" event: completes intel objectives.

	Items carry no trace of the laptop they came from, so each delivered one
	completes the oldest active objective whose laptop has been hacked. Requiring
	the hack keeps a flash drive found elsewhere from completing an objective
	nobody has touched.

	Params:
		0: SIDE - who delivered
		1: ARRAY of STRING - magazine classes delivered, one entry per item
*/
#include "script_component.hpp"

params [["_side", sideUnknown, [sideUnknown]], ["_items", [], [[]]]];
if (_side != west) exitWith {};

private _delivered = { _x == INTEL_ITEM } count _items;
private _collected = GVAR(Objectives) select {
	(_x get "state") == "ACTIVE" && { _x getOrDefault ["isCollected", false] }
};
{
	[_x, "SUCCEEDED"] call DynOps_fnc_endObjective;
} forEach (_collected select [0, _delivered]);
