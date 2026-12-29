/*
	Calculate the amount of intel player has and "cash it in"
	To be called in trigger activation when player returns to base
*/
#include "script_component.hpp"

private _intelItemsHashSet = GVAR(intelItemCosts);

private _magazines = magazines player;
private _side = side player;
private _points = 0;
private _delivered = [];

// Cycle through "magazines" player has 
// and determine if any of them are intel items
// if it's an intel item, record points value and remove from inventory
{
	if (_x in _intelItemsHashSet) then {
		_points = _points + (_intelItemsHashSet get _x);
		player removeMagazineGlobal _x;
		_delivered pushBack _x;
	}
} forEach _magazines;

// Show notification, add rating, increase side's counter
if (_points > 0) then {
	[_side, _points] call DynOps_fnc_addIntelPoints;
	// This runs on the player's machine, but objectives are tracked on the server.
	[QGVAR(delivered), [_side, _delivered]] call CBA_fnc_serverEvent;
	player addRating _points;
	["IntelDelivered", [_points]] spawn BIS_fnc_showNotification;
};
