/*
	Assigns an owning side to every location, in place. Population spends a
	faction's budget only over locations its side owns, and ownership is a
	side attribute rather than a faction one so a mission maker can say
	"large NATO force plus some CTRG" without deciding which villages CTRG
	holds (see adr/0002-population.md).

	Three layers, each overriding the one before (see
	adr/0003-ownership-rules-and-releasable-groups.md):

	1. The mission variable dynops_locations_defaultOwner (default "EAST")
	   owns every location.
	2. The mission variable dynops_locations_ownerRules (default []) reassigns
	   locations by kind. It is an array of [[kind, ...], side] rules, e.g.
	   [[["Town", "City", "military", "airport"], "EAST"]]. A rule applies to
	   a location that is any of its kinds: Farm, Hamlet, Village, Town, City,
	   military or airport. On overlap the later rule wins.
	3. Editor markers named dynops_owner_<SIDE> with any suffix reassign every
	   location whose centre lies inside the marker area. <SIDE> is read up to
	   the next underscore, so dynops_owner_WEST_1 and dynops_owner_none both
	   parse. Markers are applied in name order, so on overlap the later name
	   wins.

	Sides are WEST, EAST, GUER or none (unowned); sides and kinds are
	case-insensitive. An invalid default, rule or marker is logged and ignored
	rather than aborting, so one typo cannot disable population. A rule with
	any invalid part is ignored as a whole: applying the rest of it would hide
	the typo behind an almost correct map.

	Params:
		0: ARRAY of HashMap - annotated locations, as returned by
			DynOps_fnc_annotateLocations

	Returns: ARRAY of HashMap - the same locations, with "owner" (String:
		"WEST", "EAST", "GUER", or "" for unowned) set on each
*/
#include "script_component.hpp"

params [["_locations", [], [[]]]];

private _prefix = "dynops_owner_";

// Side names as written by mission makers -> the stored "owner" value. "none"
// maps to "" so an unowned location is falsy-comparable to any side string.
private _parseOwner = {
	params ["_text"];
	private _name = toUpper _text;
	if (_name == "NONE") exitWith { "" };
	if (_name in ["WEST", "EAST", "GUER"]) exitWith { _name };
	nil
};

private _default = missionNamespace getVariable [QGVAR(defaultOwner), "EAST"];
private _defaultOwner = if (_default isEqualType "") then { [_default] call _parseOwner } else { nil };
if (isNil "_defaultOwner") then {
	WARNING_1("Invalid %1, falling back to EAST",QGVAR(defaultOwner));
	_defaultOwner = "EAST";
};

{ _x set ["owner", _defaultOwner]; } forEach _locations;

// The first five are index-aligned with the Rust `LocationClass` enum
// (src/locations.rs).
private _classKinds = ["FARM", "HAMLET", "VILLAGE", "TOWN", "CITY"];
private _allKinds = _classKinds + ["MILITARY", "AIRPORT"];

private _rules = missionNamespace getVariable [QGVAR(ownerRules), []];
if !(_rules isEqualType []) then {
	WARNING_1("Ignoring %1: it is not an array of rules",QGVAR(ownerRules));
	_rules = [];
};

// [[KIND, ...], owner] for every rule that is valid as a whole.
private _validRules = [];
{
	private _rule = _x;
	private _kinds = [];
	private _owner = nil;
	if (_rule isEqualType [] && { count _rule == 2 } && { _rule isEqualTypeParams [[], ""] }) then {
		// A non-string is mapped to a name that is not a kind, so the check
		// below rejects it along with misspelt ones.
		_kinds = (_rule select 0) apply { if (_x isEqualType "") then { toUpper _x } else { "" } };
		_owner = [_rule select 1] call _parseOwner;
	};

	if (isNil "_owner" || { _kinds isEqualTo [] } || { (_kinds - _allKinds) isNotEqualTo [] }) then {
		WARNING_3("Ignoring rule %1 of %2: %3 is not [[kind, ...], side]",_forEachIndex,QGVAR(ownerRules),_rule);
	} else {
		_validRules pushBack [_kinds, _owner];
	};
} forEach _rules;

if (_validRules isNotEqualTo []) then {
	{
		private _location = _x;
		private _is = [_classKinds select (_location get "class")];
		if (_location getOrDefault ["isMilitary", false]) then { _is pushBack "MILITARY"; };
		if (_location getOrDefault ["isAirport", false]) then { _is pushBack "AIRPORT"; };
		{
			_x params ["_kinds", "_owner"];
			if ((_kinds arrayIntersect _is) isNotEqualTo []) then { _location set ["owner", _owner]; };
		} forEach _validRules;
	} forEach _locations;
};

// find on a lower-cased copy because find itself is case-sensitive and the
// convention is documented as case-insensitive.
private _markers = allMapMarkers select { (toLower _x) find _prefix == 0 };
_markers sort true;

private _applied = 0;
{
	private _marker = _x;
	private _suffix = _marker select [count _prefix, (count _marker) - (count _prefix)];
	private _owner = [(_suffix splitString "_") param [0, ""]] call _parseOwner;

	if (isNil "_owner") then {
		WARNING_2("Ignoring marker %1: '%2' is not one of WEST, EAST, GUER, none",_marker,_suffix);
	} else {
		{
			if ((_x get "pos") inArea _marker) then { _x set ["owner", _owner]; };
		} forEach _locations;
		_applied = _applied + 1;
	};
} forEach _markers;

INFO_5("Assigned owners: default %1, %2 of %3 rules and %4 of %5 owner markers applied",_defaultOwner,count _validRules,count _rules,_applied,count _markers);
_locations;
