/*
	Spawns the target of an "HVT" objective: an officer of the owning faction
	with a fireteam as bodyguard. A faction without an officer class (Syndikat)
	is represented by the fireteam's own leader.

	The group is an ordinary one: no waypoints, nothing disabled, and listed and
	tagged like the groups DynOps_fnc_populateLocation spawns, so whatever
	commands those can command this one too.

	Params:
		0: HashMap - the location

	Returns: ARRAY - [target, entities, group], or [] if it could not be spawned
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]]];

private _faction = [_location get "owner"] call DynOps_fnc_enemyFaction;
private _factionData = GVARMAIN(FactionData) getOrDefault [_faction, createHashMap];
private _side = _factionData getOrDefault ["Side", sideUnknown];

// The faction's smallest infantry group that is still a bodyguard; pairs are
// sentries and sniper teams.
private _guards = configNull;
private _guardUnits = [];
{
	{
		private _units = "true" configClasses _x;
		private _size = count _units;
		if (_size >= 3 && { isNull _guards || { _size < count _guardUnits } }) then {
			_guards = _x;
			_guardUnits = _units;
		};
	} forEach ("true" configClasses (_x >> _faction >> "Infantry"));
} forEach ("true" configClasses (configFile >> "CfgGroups"));
if (isNull _guards) exitWith {
	WARNING_1("Faction %1 has no infantry group to guard a commander",_faction);
	[]
};

private _pos = [_location, getText (_guardUnits # 0 >> "vehicle")] call DynOps_fnc_findSpawnPosition;
if (_pos isEqualTo []) exitWith { [] };

private _group = [_pos, _side, _guards] call BIS_fnc_spawnGroup;
if (isNull _group) exitWith { [] };

private _officers = _factionData getOrDefault ["Soldier_Officer", []];
if (_officers isNotEqualTo []) then {
	private _officer = _group createUnit [_officers # 0, _pos, [], 3, "NONE"];
	_group selectLeader _officer;
};
_group setBehaviour "SAFE";
_group deleteGroupWhenEmpty true;

// Do not add waypoints here without naming each "dynops_population" at once:
// population takes any other waypoint in its groups for an order from outside,
// such as Zeus, and stops managing the group.
_group setVariable [QEGVAR(population,Location), _location];
_group setVariable [QEGVAR(population,Faction), _faction];
EGVAR(population,Groups) pushBack _group;

[leader _group, units _group, _group];
