# Objectives

Gives BLUFOR players something to do on a populated map: a fixed number of
objectives is active at a time, each at an enemy-owned location, and a new one
starts whenever one ends. The extension chooses the location and the kind of
objective; SQF collects the facts, spawns the result and watches it. Locations
and their owners come from [location detection](locations.md#ownership), the
enemies around them from [population](population.md).

## Kinds of objective

| Type | Spawned | Succeeds when | Marker |
|---|---|---|---|
| `DESTROY` | a weapons cache or an empty, locked vehicle of the owning faction | it is destroyed | exact |
| `HVT` | an officer of the owning faction with its smallest infantry group of three or more as bodyguard | the officer is dead | search area |
| `INTEL` | a laptop on a table | the flash drive copied from it is brought to the delivery marker | search area |

A search area is a circle of 200 m radius that contains the target but is not
centred on it. Every objective is an Arma task for the whole BLUFOR side, so
players who join later see it too.

"Owning faction" is the faction with the largest `dynops_population_budgets`
entry on the owning side, or CSAT or AAF if that side has no budget. A faction
without an officer class, such as Syndikat, is represented by the leader of the
bodyguard. What a faction can lose to a `DESTROY` objective is listed in the
config class `CfgDynOpsObjectiveAssets`, which other addons can extend.

## Mission setup

Set these in `initServer.sqf`. Only the first is required.

| Variable | Default | Meaning |
|---|---|---|
| `dynops_objectives_enabled` | `false` | turns objectives on |
| `dynops_objectives_count` | `3` | how many are active at a time |
| `dynops_objectives_types` | `["DESTROY", "HVT", "INTEL"]` | kinds that may be chosen |
| `dynops_objectives_enemySides` | `["EAST", "GUER"]` | owners whose locations are used; `WEST` is not accepted |
| `dynops_objectives_deliveryMarker` | `"dynops_objectives_delivery"` | marker that intel is brought to |
| `dynops_objectives_seed` | `0` | varies the sequence of choices; only the last five digits count |

```sqf
dynops_objectives_enabled = true;
dynops_objectives_seed = 7;
```

`INTEL` needs a marker named `dynops_objectives_delivery` at the players' base,
placed in the editor. A rectangle or ellipse is used as drawn, but never smaller
than 10 m from its centre to its edge; an icon counts as that minimum. Without
the marker a warning is logged and no intel objectives are started. The mission
needs no trigger.

A complete example is the [`DynOps_Tanoa`
mission](../missions/DynOps_Tanoa.Tanoa/initServer.sqf). Its delivery marker is a
circle of 25 m radius around the respawn point.

## What runs where

Only the server needs this mod. Players can join without it, and without CBA.

| Piece | Runs on | Reaches clients as |
|---|---|---|
| choosing, spawning, checking and cleaning up | server | ordinary vanilla objects and units |
| tasks and their notifications | server calls `BIS_fnc_taskCreate` and `BIS_fnc_taskSetState` | the vanilla task framework, which also updates players who join later |
| search areas | server | global markers |
| hacking the laptop | the player's client, as code the server sends with the vanilla `BIS_fnc_holdActionAdd`, also to players who join later | the drive goes into the player's inventory; public variables on the laptop tell the server, and tell the clients whether a drive is available |
| delivery | server, by looking for living BLUFOR players with a flash drive at the marker | the drive disappears and the task succeeds |

A mission that restricts `CfgRemoteExec` must still allow `playMove` and
`playSound3D`, which the hack uses for its animation and sound.

## Life of an objective

Objectives start once population has finished and a BLUFOR player is alive on
the server. Every five seconds the server checks the active ones, removes old
leftovers and starts at most one new objective.

Starting one takes a few checks: the location is chosen, the engine preloads its
surroundings, for up to a minute, and then a free position in it is searched. The
position is at least 300 m from every player at that moment; a bodyguard stands a
few metres around it. If nothing can be spawned, the next check tries another
location. When none is left, that is logged once and everything is tried again
after 30 seconds.

An objective is `ACTIVE` until it becomes either `SUCCEEDED` or `CANCELED`, and
then never changes again. A destroyed asset or killed officer counts at once,
however quickly the game removes the wreck. An objective is canceled when its
target is deleted rather than destroyed, or when its location's `owner` is no
longer an enemy side.

What an ended objective spawned stays until no player is within 1000 m of any
of it, and for at least a minute. Then it is deleted together with the finished
task, which disappears from the players' task list. Until then the location is
not used again.

A laptop hands out one flash drive. It offers another while its objective is
active and the living BLUFOR players hold fewer drives than there are active
objectives with a hacked laptop, so losing the player who carries the drive does
not lose the objective.

Flash drives do not record where they came from: each one delivered completes the
oldest active intel objective whose laptop has been hacked, and earns BLUFOR its
intel points. Drives are only taken while such an objective exists. A spare drive
therefore still completes a later objective as soon as its laptop is hacked. Spares
come from a canceled objective, from a drive that was dropped or left on a body,
replaced, and then picked up again, from elsewhere in the mission, or from two
players finishing the same hack at the same moment.

The bodyguard is an ordinary group that stays where it spawned. Unlike
population's groups it is never frozen by Dynamic Simulation. It is listed in
`DynOps_population_Groups` and tagged like [population's own
groups](../addons/population/README.md#mission-setup), so Zeus or any other
controller can give it orders. Once one has, by adding a waypoint, population
[releases the group](population.md#frozen-and-released-groups), and its survivors
are not deleted when the objective is cleaned up and stay in that list.

## Extension protocol

| Command | Args | Returns |
|---|---|---|
| `objectives:pick` | `seed: u64`, `kinds: String`, `previous: i64`, `candidates: String` | `[locIdx, kind]`, or `[]` if nothing is eligible; invalid input is a protocol error |

The command is stateless. It neither needs nor touches the session that
[`locations:*`](locations.md#extension-protocol) and
[`population:*`](population.md#extension-protocol) share, so it can be called at
any time, including while one of those is in progress.

- `kinds`: the enabled kinds, comma-separated: `0` destroy, `1` HVT, `2` intel.
- `previous`: the kind picked last, or `-1` for none.
- `candidates`: one line per location, blank lines ignored. `locIdx` is the
  index of the line, from 0.

```
class,military,airport,occupied,distance
```

- `class`: the `classIndex` of `locations:page`.
- `military`, `airport`, `occupied`: `0` or `1`. Occupied means the location
  has an objective or the leftovers of one, or that spawning there just failed.
- `distance`: metres from the nearest player to the edge of the location's box, 0
  inside it; finite and not negative.

```sqf
private _lines = ["2,0,0,0,1500", "3,1,0,0,2600"] joinString endl;
"dynops" callExtension ["objectives:pick", [42, "0,1,2", -1, _lines]];
```

### Choice

First a kind is drawn, each being equally likely among those that are enabled
and have an eligible location. `previous` is left out unless it is the only one.
Then a location is drawn, in proportion to its distance score times its
suitability for that kind. The same arguments always give the same answer.

A location is not eligible if it is occupied, closer than 300 m, or has
suitability 0.

| Distance to the nearest player | Score |
|---|---|
| under 300 m | 0 |
| 300 m to 1000 m | rises from 0.1 to 1 |
| 1000 m to 4000 m | 1 |
| beyond 4000 m | halves every 1000 m |

| Suitability | Farm | Hamlet | Village | Town | City | Military | Airport |
|---|---|---|---|---|---|---|---|
| destroy | 2 | 3 | 4 | 2 | 1 | +4 | +2 |
| HVT | 0 | 1 | 2 | 4 | 4 | +6 | +2 |
| intel | 1 | 1 | 2 | 3 | 3 | +4 | +2 |

## Why it works this way

### Why one stateless command, not a session

`callExtension` caps what a call returns at 10240 bytes, but [not what is sent to
it](https://community.bistudio.com/wiki/callExtension). One line per location is
about 6 KB for Tanoa's 417 locations and 15 KB for Altis' 1106, and the answer is
a few bytes, so there is nothing to chunk.

A session would also be harmful. Objectives are chosen while the mission is being
played, and sharing the one session slot would let a pick destroy a `locations:*`
or `population:*` session in progress, for example one started from the debug
console by the location marker tool.

### Why the extension gets facts, not weights

Population sends one finished weight per location. Here the weight also depends on
the kind of objective, and that relation is what needs tuning and tests that run
without the game. Filtering by owner stays in SQF, next to the ownership data.

### Why the kind is drawn first

Drawing kind and location from one pool would tie the mix of objectives to the
map. Most locations are farms, where an officer has no business, so officers would
be rare.

Avoiding the previous kind is a preference, not a rule, because a repeated
objective is better than none. For the same reason distant locations are unlikely
rather than impossible. The two hard limits are the ones players would see as
broken: a second objective in the same place, and one appearing in front of them.

### Why the nearest player, not the players' centre

The centre of a split team can be far from everyone, so it cannot tell whether a
spawn would be seen. The distance is taken to the location's box rather than to
its centre, because the target can be anywhere in the box and a town's corners can
be 400 m from its centre. Beyond the comfortable band the score falls exponentially,
since the number of locations grows with distance and would outweigh a gentler
decay.

Because picks depend on where the players are, a seed does not replay a whole
mission.

### Why objectives are polled

Cancellation (a deleted target, a changed owner) raises no single event, and
polling treats a target that moved to a headless client like a local one. Kills
are also reported by an event, because a wreck that is removed between two checks
would look like a deleted target. One
function decides the state without changing anything, and another is the only one
to write it, and only while it is `ACTIVE`. An objective therefore cannot be both
active and completed, or end twice.

### Why the bodyguard is in population's list

Population assigns `DynOps_population_Groups` once, before objectives start, and
never deletes a group from it, so adding to it is safe. Objectives remove their
own group on cleanup. If something else deletes the group, the objective is
canceled like any other whose target vanished.

Groups that got orders from outside are kept because somebody else, such as a Zeus,
is using them by then, and their units would vanish in the middle of it.

Population takes any waypoint it does not know for an order from outside, and the
engine gives every group a start waypoint. `DynOps_fnc_claimWaypoints` marks the
bodyguard's as known, as it does for population's own groups. Without it every
bodyguard would be released within seconds and never cleaned up.

### Why intel is a laptop

A document lying on the ground would be gone with the player who carries it, and
the objective could not be completed. A laptop can hand out another drive.

### Why not `DynOps_fnc_deliverIntel`

The intel addon's own delivery has to be called on the player's machine and shows
a notification defined in this mod's config, so it needs the mod there. A marker
checked by the server does not. Its absence can also be detected, unlike that of a
trigger, so intel objectives that nobody could finish are never started.

### Why not a different item per laptop

It would identify each delivery exactly, but needs item configs that every client
would have to load.

Without identity, drives can only be counted, which is why spares keep some value.

### Why objectives are off by default

Every location belongs to EAST unless the mission says otherwise, so an addon that
started by itself would put tasks into every mission that loads it.
