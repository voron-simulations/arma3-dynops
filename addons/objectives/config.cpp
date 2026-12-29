#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        name = COMPONENT_NAME;
        units[] = {};
        weapons[] = {};
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {"dynops_main", "dynops_extension", "dynops_factions", "dynops_locations", "dynops_population", "dynops_intel", "cba_main"};

        VERSION_CONFIG;
    };
};

#include "CfgDynOpsObjectiveAssets.hpp"
#include "CfgEventHandlers.hpp"
#include "CfgFunctions.hpp"
