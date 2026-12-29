/*
	The box objectives may be placed in: the location's own, but at least 25 m
	from centre to edge. A farm of two buildings is a box with no width, which no
	point is inside of.

	Params:
		0: HashMap - the location

	Returns: ARRAY - [centre, a, b, direction, true], as inArea takes it
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]]];

[_location get "pos", (_location get "a") max 25, (_location get "b") max 25, _location get "dir", true];
