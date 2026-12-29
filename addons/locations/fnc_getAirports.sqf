/*
	Computes the ground each airfield on the current map takes up: the main
	airport (cfgWorlds >> worldName) plus each class under its SecondaryAirports.

	The area is the smallest rectangle along the runway (ilsDirection) that
	holds the taxi points (ilsTaxiIn + ilsTaxiOff), widened by a margin for the
	aprons and hangars beside them. An airfield without taxi points is logged and
	left out, because nothing else in its config tells how large it is.

	Returns: ARRAY of [[x, y], a, b, dir, true] - one area per airfield, as inArea
		takes it
*/
#include "script_component.hpp"

// Enough to reach at least one building at every airfield of the maps in data/;
// at 50 m, those of Altis and Stratis are partly missed.
private _margin = 100;

private _world = configFile >> "cfgWorlds" >> worldName;
private _configs = ("true" configClasses (_world >> "SecondaryAirports")) + [_world];

private _areas = [];
{
	private _taxi = getArray (_x >> "ilsTaxiIn") + getArray (_x >> "ilsTaxiOff");
	if (count _taxi < 2) then {
		WARNING_1("Ignoring airfield %1: it has no taxi points",configName _x);
	} else {
		// ilsDirection is [x, up, y].
		getArray (_x >> "ilsDirection") params [["_east", 0], "", ["_north", 1]];
		private _dir = _east atan2 _north;

		// Coordinates of the taxi points across and along the runway.
		private _across = [];
		private _along = [];
		for "_i" from 0 to (count _taxi - 2) step 2 do {
			private _pointX = _taxi select _i;
			private _pointY = _taxi select (_i + 1);
			_across pushBack (_pointX * cos _dir - _pointY * sin _dir);
			_along pushBack (_pointX * sin _dir + _pointY * cos _dir);
		};

		private _midAcross = (selectMin _across + selectMax _across) / 2;
		private _midAlong = (selectMin _along + selectMax _along) / 2;
		_areas pushBack [
			[_midAcross * cos _dir + _midAlong * sin _dir, _midAlong * cos _dir - _midAcross * sin _dir],
			(selectMax _across - selectMin _across) / 2 + _margin,
			(selectMax _along - selectMin _along) / 2 + _margin,
			_dir,
			true
		];
	};
} forEach _configs;

_areas;
