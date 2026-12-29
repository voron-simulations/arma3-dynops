#include "script_component.hpp"

if (!isMultiplayer || isServer) then {
	// DynOps_fnc_initPopulation publishes its group list even when it has nothing
	// to spawn, and spawns everything within the frame that creates the list, so
	// seeing the list means population is over.
	[
		{ time > 0 && { !isNil QEGVAR(population,Groups) } },
		{ call DynOps_fnc_initObjectives; }
	] call CBA_fnc_waitUntilAndExecute;
};
