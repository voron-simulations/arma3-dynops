/*
	Spawns the target of a "DESTROY" objective: a weapons cache or an empty,
	locked vehicle from CfgDynOpsObjectiveAssets.

	Params:
		0: HashMap - the location

	Returns: ARRAY - [target, entities, group], or [] if it could not be spawned
*/
#include "script_component.hpp"

params [["_location", createHashMap, [createHashMap]]];

private _owner = _location get "owner";
private _config = configFile >> "CfgDynOpsObjectiveAssets";
private _entry = _config >> ([_owner] call DynOps_fnc_enemyFaction);
if (!isArray _entry) then { _entry = _config >> _owner; };

private _classes = getArray _entry select { isClass (configFile >> "CfgVehicles" >> _x) };
if (_classes isEqualTo []) exitWith { [] };

private _class = selectRandom _classes;
private _pos = [_location, _class] call DynOps_fnc_findSpawnPosition;
if (_pos isEqualTo []) exitWith { [] };

private _asset = createVehicle [_class, _pos, [], 0, "NONE"];
if (isNull _asset) exitWith { [] };
_asset setDir random 360;

// Settling on uneven ground can damage a vehicle, and one that blows up on
// arrival would complete the objective by itself.
_asset allowDamage false;
[{ _this allowDamage true; }, _asset, 5] call CBA_fnc_waitAndExecute;

// A stolen vehicle would take the objective with it.
if (_asset isKindOf "LandVehicle") then { _asset lock 2; };

[_asset, [_asset], grpNull];
