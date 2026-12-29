/*
	Finds room for an object inside a location, out of the players' sight. The
	location should be preloaded, see DynOps_fnc_tickObjectives.

	The distance to the players is checked here again, although the location was
	picked by it: they may have moved since, and findEmptyPosition may answer with
	a position outside the box.

	Params:
		0: HashMap - the location
		1: STRING - CfgVehicles class that has to fit

	Returns: ARRAY - position on dry land and at least MIN_PLAYER_DISTANCE from
		every player, or [] if there is none
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]], ["_class", "", [""]]];

private _area = [_location] call DynOps_fnc_locationArea;
_area params ["_pos", "_a", "_b"];
private _radius = sqrt ((_a * _a) + (_b * _b));

private _found = [];
for "_try" from 1 to 20 do {
	private _candidate = _pos getPos [_radius * sqrt random 1, random 360];
	if (_candidate inArea _area) then {
		private _empty = _candidate findEmptyPosition [0, SPAWN_SEARCH_DISTANCE, _class];
		if (
			_empty isNotEqualTo []
			&& { !surfaceIsWater _empty }
			&& { allPlayers findIf { (_x distance2D _empty) < MIN_PLAYER_DISTANCE } == -1 }
		) then { _found = _empty; };
	};
	if (_found isNotEqualTo []) exitWith {};
};
_found;
