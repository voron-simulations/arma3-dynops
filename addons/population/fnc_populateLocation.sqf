/*
	Spawns one CfgGroups group at a location and gives it something to do:
	garrisons the location's buildings when at least 4 free building positions
	are left, otherwise sets it patrolling inside the location's bounding box.

	If LAMBS Danger is loaded (lambs_wp_fnc_taskGarrison exists) its garrison
	is used in preference to the vanilla one. It is detected at runtime, not
	declared as a dependency, so the addon works without it.

	Several groups can be assigned to one location, so the free building
	positions are tracked on the location HashMap itself, which every call for
	that location shares by reference:
		"garrisonSlots" - ARRAY of positions not yet taken by a garrisoned
			group. Computed on the first call for the location, then only
			shrunk; nothing returns a slot when a group dies. Both garrison
			implementations draw from it, so a location stops garrisoning
			once fewer than 4 positions are left and sends the group on patrol.

	The group is tagged so a later cleanup/respawn system has a handle:
		dynops_population_Location - the location HashMap it was spawned for
		dynops_population_Faction - the faction class it belongs to

	The group is opted in to Dynamic Simulation, and stays under this addon's
	control until something else gives it a waypoint, see
	DynOps_fnc_releaseOrderedGroups.

	Params:
		0: HashMap - the target location, as in DynOps_locations_Locations
		1: CONFIG - the CfgGroups group to spawn
		2: STRING - faction class the group is spawned for; its side comes
			from DynOps_FactionData

	Returns: GROUP - the spawned group, or grpNull if it could not be created
*/
#include "script_component.hpp"

params [
	["_location", createHashMap, [createHashMap]],
	["_groupConfig", configNull, [configNull]],
	["_faction", "", [""]]
];

private _side = (GVARMAIN(FactionData) getOrDefault [_faction, createHashMap]) getOrDefault ["Side", sideUnknown];
// isEqualType would accept sideUnknown too, so test membership instead.
if !(_side in [west, east, resistance, civilian]) exitWith {
	WARNING_1("Cannot populate: no side known for faction '%1'",_faction);
	grpNull
};

private _pos = _location get "pos";
private _a = _location get "a";
private _b = _location get "b";
private _dir = _location get "dir";
private _area = [_pos, _a, _b, _dir, true];
// Circle enclosing the OBB: nearestTerrainObjects has no rotated-box query, so
// search the circle and filter by inArea.
private _radius = sqrt ((_a * _a) + (_b * _b));

private _group = [_pos, _side, _groupConfig] call BIS_fnc_spawnGroup;
if (isNull _group) exitWith {
	WARNING_2("BIS_fnc_spawnGroup failed for %1 at %2",configName _groupConfig,_pos);
	grpNull
};

// Positions are collected once per location and shared by all its groups: the
// vanilla garrison teleports units and disables their pathing, so two groups
// handed the same positions would be stuck inside each other for good.
if !("garrisonSlots" in _location) then {
	// Same type list as DynOps_fnc_collectBuildings, so the garrison considers
	// exactly the buildings detection counted. Non-enterable ones simply yield no
	// positions.
	private _houses = nearestTerrainObjects [_pos, ["BUILDING", "HOUSE"], _radius, false, true];
	_houses = _houses select { (getPos _x) inArea _area };
	private _allSlots = [];
	{ _allSlots append (_x buildingPos -1); } forEach _houses;
	_location set ["garrisonSlots", _allSlots];
};
// Arrays are references, so removing from this one updates the location.
private _slots = _location get "garrisonSlots";

if (count _slots >= 4) then {
	if (isNil "lambs_wp_fnc_taskGarrison") then {
		{
			// Units beyond the available slots stay where they spawned.
			if (_slots isEqualTo []) exitWith {};
			private _slot = _slots deleteAt (floor random count _slots);
			_x setPosATL _slot;
			doStop _x;
			_x disableAI "PATH";
		} forEach units _group;
	} else {
		// LAMBS filters the building positions it finds with this area, so the
		// search circle only has to enclose the box. A circle of the longer
		// half-extent instead would reach into neighbouring settlements on long
		// locations and miss the corners of the box.
		[_group, _pos, _radius, [_a, _b, _dir, true], true, false, -1] call lambs_wp_fnc_taskGarrison;

		// LAMBS cannot see positions earlier groups already took and does not
		// report the ones it used, so only the count is accounted for here. Which
		// slots are dropped is irrelevant: LAMBS never reads the array, the count
		// just decides when later groups are sent on patrol instead.
		for "_i" from 1 to ((count units _group) min (count _slots)) do {
			_slots deleteAt (floor random count _slots);
		};
	};
} else {
	// Rejection sampling inside the rotated box: inArea owns the angle
	// convention, so no marker-direction math is repeated here. Water is
	// rejected so coastal locations do not send infantry swimming.
	private _randomPoint = {
		private _point = _pos;
		for "_try" from 1 to 20 do {
			private _candidate = _pos getPos [_radius * sqrt random 1, random 360];
			if ((_candidate inArea _area) && { !surfaceIsWater _candidate }) exitWith { _point = _candidate; };
		};
		_point
	};

	for "_i" from 1 to (3 + floor random 3) do {
		private _waypoint = _group addWaypoint [call _randomPoint, 0];
		_waypoint setWaypointType "MOVE";
	};
	private _cycle = _group addWaypoint [_pos, 0];
	_cycle setWaypointType "CYCLE";
};

// All of them, including the HOLD that the LAMBS garrison adds and the implicit
// start waypoint at index 0, so that what is left unnamed is someone else's.
{ _x setWaypointName OWN_WAYPOINT_NAME; } forEach waypoints _group;
// See DynOps_fnc_isOwnWaypoint: without this, an engine that keeps no name for
// the start waypoint would have every group released at once.
if (waypointName [_group, 0] != OWN_WAYPOINT_NAME) then {
	_group setVariable [QGVAR(UnnamedStart), waypointPosition [_group, 0]];
};

_group setVariable [QGVAR(Location), _location];
_group setVariable [QGVAR(Faction), _faction];
_group deleteGroupWhenEmpty true;
_group enableDynamicSimulation true;

_group;
