/*
	Finds room for an object inside a location.

	Params:
		0: HashMap - the location
		1: STRING - CfgVehicles class that has to fit

	Returns: ARRAY - position on dry land, or [] if there is no room
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]], ["_class", "", [""]]];

private _pos = _location get "pos";
// A farm of two buildings is a box with no width, which no point is inside of.
private _a = (_location get "a") max 25;
private _b = (_location get "b") max 25;
private _area = [_pos, _a, _b, _location get "dir", true];
private _radius = sqrt ((_a * _a) + (_b * _b));

private _found = [];
for "_try" from 1 to 20 do {
	private _candidate = _pos getPos [_radius * sqrt random 1, random 360];
	if (_candidate inArea _area) then {
		private _empty = _candidate findEmptyPosition [0, 30, _class];
		if (_empty isNotEqualTo [] && { !surfaceIsWater _empty }) then { _found = _empty; };
	};
	if (_found isNotEqualTo []) exitWith {};
};
_found;
