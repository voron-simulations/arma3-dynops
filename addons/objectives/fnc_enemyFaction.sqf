/*
	The faction an objective's units and vehicles are taken from: the one with
	the largest population budget on the owning side, because that is who the
	players meet there.

	Params:
		0: STRING - the location's owner, "EAST" or "GUER"

	Returns: STRING - faction class; a vanilla one if the side has no budget
*/
#include "script_component.hpp"

params [["_owner", "", [""]]];

private _faction = ["IND_F", "OPF_F"] select (_owner == "EAST");
private _largest = 0;
{
	_x params [["_candidate", "", [""]], ["_budget", 0, [0]]];
	private _side = (GVARMAIN(FactionData) getOrDefault [_candidate, createHashMap]) getOrDefault ["Side", sideUnknown];
	if (str _side == _owner && { _budget > _largest }) then {
		_faction = _candidate;
		_largest = _budget;
	};
} forEach (missionNamespace getVariable [QEGVAR(population,budgets), []]);

_faction;
