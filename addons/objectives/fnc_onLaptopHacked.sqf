/*
	Handler for the intel addon's "laptopHacked" event: notes that the intel of
	the objective this laptop belongs to is now in the players' hands. Laptops
	the mission placed itself belong to no objective and are ignored.

	Params:
		0: OBJECT - the laptop
*/
#include "script_component.hpp"

params [["_laptop", objNull, [objNull]]];

{
	if ((_x get "type") == "INTEL" && { (_x get "target") isEqualTo _laptop }) exitWith {
		_x set ["isCollected", true];
	};
} forEach GVAR(Objectives);
