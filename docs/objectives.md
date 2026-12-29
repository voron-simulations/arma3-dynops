# Objectives

Gives BLUFOR players something to do on a populated map: a fixed number of
objectives is active at a time, each at an enemy-owned location, and a new one
starts whenever one ends. The extension chooses the location and the kind of
objective; SQF collects the facts, spawns the result and watches it. See
[`adr/0004-dynamic-objectives.md`](../adr/0004-dynamic-objectives.md) for the
design, and [Ownership](locations.md#ownership) for who owns a location.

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
| `dynops_objectives_seed` | `0` | varies the sequence of choices |

```sqf
dynops_objectives_enabled = true;
dynops_objectives_seed = 7;
```

`INTEL` needs a marker named `dynops_objectives_delivery` at the players' base,
placed in the editor. A rectangle or ellipse is used as drawn, but never smaller
than 10 m from its centre to its edge; an icon counts as that minimum. Without
the marker a warning is logged and no intel objectives are started. The mission
needs no trigger.

## What runs where

Only the server needs this mod. Players can join without it, and without CBA.

| Piece | Runs on | Reaches clients as |
|---|---|---|
| choosing, spawning, checking and cleaning up | server | ordinary vanilla objects and units |
| tasks and their notifications | server calls `BIS_fnc_taskCreate` and `BIS_fnc_taskSetState` | the vanilla task framework, which also updates players who join later |
| search areas | server | global markers |
| hacking the laptop | the player's client, as code the server sends with the vanilla `BIS_fnc_holdActionAdd`, also to players who join later | the drive goes into the player's inventory; a public variable on the laptop tells the server |
| delivery | server, by looking for living BLUFOR players with a flash drive at the marker | the drive disappears and the task succeeds |

A mission that restricts `CfgRemoteExec` must still allow `playMove` and
`playSound3D`, which the hack uses for its animation and sound.

## Life of an objective

Objectives start once population has finished and a BLUFOR player is alive on
the server. Every five seconds the server checks the active ones, removes old
leftovers and starts at most one new objective. If no location is suitable it
logs that once and tries again every 30 seconds.

An objective is `ACTIVE` until it becomes either `SUCCEEDED` or `CANCELED`, and
then never changes again. It is canceled when its target is deleted rather than
destroyed, or when its location's `owner` is no longer an enemy side.

What an ended objective spawned stays until no player is within 1000 m of any
of it. Until then its location is not used again.

For intel, a hacked laptop can be hacked again, so losing the player who carries
the flash drive does not lose the objective. Flash drives do not record where
they came from: each one delivered completes the oldest active intel objective
whose laptop has been hacked, and earns BLUFOR its intel points. Drives are only
taken while such an objective exists.

The bodyguard is an ordinary group without waypoints. It is listed in
`DynOps_population_Groups` and tagged like [population's own
groups](../addons/population/README.md#mission-setup), so Zeus or any other
controller can give it orders.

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
  still has an objective or the leftovers of one.
- `distance`: metres to the nearest player, finite and not negative.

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
