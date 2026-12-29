

#define COMPONENT population
#define COMPONENT_BEAUTIFIED DynOps Population

#include "\dw\dynops\addons\main\script_mod.hpp"

// Marks the waypoints this addon placed; any other name on a populated group's
// waypoint means someone else gave it an order.
#define OWN_WAYPOINT_NAME "dynops_population"

// Seconds between checks for such orders. This is the longest an ordered
// garrison stands still before it obeys.
#define ORDER_CHECK_INTERVAL 5
