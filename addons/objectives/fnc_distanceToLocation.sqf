/*
	Distance from the nearest player to a location's box, not to its centre: a
	target may be placed anywhere in the box, and a town's corners can be 400 m
	from its centre. tests/integration.rs checks the same formula on map data.

	Params:
		0: HashMap - the location
		1: ARRAY of Object - the players, not empty

	Returns: NUMBER - metres, 0 if a player is inside
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]], ["_team", [], [[]]]];

([_location] call DynOps_fnc_locationArea) params ["_pos", "_a", "_b", "_dir"];

selectMin (_team apply {
	private _distance = _x distance2D _pos;
	// The a axis points east at direction 0, hence sin for a and cos for b.
	private _bearing = (_pos getDir _x) - _dir;
	private _outsideA = 0 max (abs (_distance * sin _bearing) - _a);
	private _outsideB = 0 max (abs (_distance * cos _bearing) - _b);
	sqrt ((_outsideA * _outsideA) + (_outsideB * _outsideB))
});
