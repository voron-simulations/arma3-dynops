/*
	Spawns the target of an "INTEL" objective: a laptop on a table, hacked the
	way the intel addon does it and delivered to DynOps_fnc_resolveDeliveries.

	A laptop rather than a document on the ground, because it can be hacked
	again: if the player carrying the data is lost, the objective is not.

	Params:
		0: HashMap - the location

	Returns: ARRAY - [target, entities, group], or [] if it could not be spawned
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]]];

private _tableClass = "Land_CampingTable_F";
private _pos = [_location, _tableClass] call DynOps_fnc_findSpawnPosition;
if (_pos isEqualTo []) exitWith { [] };

private _dir = random 360;
private _table = createVehicle [_tableClass, _pos, [], 0, "CAN_COLLIDE"];
_table setDir _dir;
_table setVectorUp [0, 0, 1];

private _laptop = createVehicle ["Land_Laptop_unfolded_F", _pos, [], 0, "CAN_COLLIDE"];
_laptop setDir _dir;
_laptop setPosASL (_table modelToWorldWorld [0, 0, (boundingBoxReal _table) # 1 # 2]);

// Both are physics objects: a passing vehicle would knock the laptop off.
_table enableSimulationGlobal false;
_laptop enableSimulationGlobal false;

_laptop call DynOps_fnc_initLaptop;

[_laptop, [_laptop, _table], grpNull];
