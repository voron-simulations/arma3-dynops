// DynOps is a server-side mod and reads these once the mission clock runs.
// Players need neither the mod nor this file's variables.

// CSAT Pacific holds the settlements and sites worth holding, Syndikat the
// countryside around them.
dynops_locations_defaultOwner = "GUER";
dynops_locations_ownerRules = [[["military", "airport", "Town", "City"], "EAST"]];

// A point buys roughly one soldier, so this is at most about 340 AI.
dynops_population_budgets = [["OPF_T_F", 200], ["IND_C_F", 140]];
dynops_population_seed = 1;

// Intel is delivered at the marker dynops_objectives_delivery in mission.sqm.
dynops_objectives_enabled = true;
