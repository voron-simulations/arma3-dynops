

#define COMPONENT objectives
#define COMPONENT_BEAUTIFIED DynOps Objectives

#include "\dw\dynops\addons\main\script_mod.hpp"

// How often objectives are checked. A destroyed target must not be cleaned up by
// the engine between two checks, which takes minutes, so this can be slow.
#define TICK_SECONDS 5
// Pause after a failed attempt to start an objective. Collecting candidates
// walks every location, so an impossible pick must not be repeated each tick.
#define RETRY_SECONDS 30
// Leftovers are only deleted while no player is closer than this.
#define CLEANUP_DISTANCE 1000
// Radius of the area the players are sent to when the exact spot is withheld.
#define SEARCH_RADIUS 200
// Smallest half-size of the delivery area, in metres.
#define MIN_DELIVERY_SIZE 10
// What DynOps_fnc_initLaptop hands to whoever hacks the laptop.
#define INTEL_ITEM "FlashDisk"
// Index-aligned with the Rust `Kind` enum (src/objectives.rs).
#define OBJECTIVE_TYPES ["DESTROY", "HVT", "INTEL"]
