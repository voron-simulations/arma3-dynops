#include "script_component.hpp"

if (!isMultiplayer || isServer) then {
	// Same reason as in the locations addon: the mission's init scripts, which
	// may set the distance, have only been launched once the clock runs.
	[{ time > 0 }, { call DynOps_fnc_initDynamicSimulation; }] call CBA_fnc_waitUntilAndExecute;
};
