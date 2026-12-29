

#define COMPONENT objectives
#define COMPONENT_BEAUTIFIED DynOps Objectives

#include "\dw\dynops\addons\main\script_mod.hpp"

// How often objectives are checked.
#define TICK_SECONDS 5
// Pause when no location is eligible. Collecting candidates walks every
// location, so an impossible pick must not be repeated each tick.
#define RETRY_SECONDS 30
// How long the engine may take to preload a location before it is searched anyway.
#define PRELOAD_SECONDS 60
// Nothing is spawned closer than this to a player. Same as MIN_DISTANCE in
// src/objectives.rs, which keeps such locations from being picked.
#define MIN_PLAYER_DISTANCE 300
// How far from a tried point findEmptyPosition may look.
#define SPAWN_SEARCH_DISTANCE 30
// How long an ended objective stays in the task list at least.
#define TASK_RESULT_SECONDS 60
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
