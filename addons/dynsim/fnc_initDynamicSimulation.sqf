/*
	Switches on Arma's Dynamic Simulation, which freezes opted-in groups while
	no player or enemy unit is near them. It only affects groups that something
	called enableDynamicSimulation on, so units placed by the mission maker are
	left alone.

	Reads the mission variable dynops_dynsim_groupDistance - NUMBER of metres
	within which a group wakes up, default 1000. Arma's own default of 500 is
	within sight and rifle range in open country, so players would see and shoot
	statues.
*/
#include "script_component.hpp"

private _default = 1000;
private _distance = missionNamespace getVariable [QGVAR(groupDistance), _default];
if !(_distance isEqualType 0 && { _distance > 0 }) then {
	WARNING_2("Invalid %1, falling back to %2",QGVAR(groupDistance),_default);
	_distance = _default;
};

"Group" setDynamicSimulationDistance _distance;
enableDynamicSimulationSystem true;

INFO_1("Dynamic simulation on, groups wake within %1 m",_distance);
