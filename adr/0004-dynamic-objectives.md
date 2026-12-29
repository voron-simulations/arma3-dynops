# 4. Dynamic objectives at enemy-owned locations

## Status

Accepted

## Context

Location detection (ADR 0001) and population (ADR 0002) produce a map full of
settlements held by AI, but give the players no reason to visit any of them.
Objectives have to keep appearing for as long as the mission runs, at places
that suit them and that the players can reach.

Four facts constrain the design:

- Objectives are chosen while the mission is being played. Locations and
  population use the extension once, at the start, through one shared session.
- `callExtension` caps what a call returns at 10240 bytes, but not what is sent
  to it (<https://community.bistudio.com/wiki/callExtension>). One line per
  location is about 6 KB for Tanoa's 417 locations and 15 KB for Altis' 1106.
- Only the dedicated server is certain to have this mod. Players may join with
  neither DynOps nor CBA, so no function, notification or other config of ours
  can be relied on where they are.
- The intel addon lets players hack a laptop for a flash drive and cash drives in
  for points. Hacking sends vanilla code to the clients, but delivery assumes they
  have the mod: a mission trigger has to call `DynOps_fnc_deliverIntel` on the
  player's machine, which then shows a notification defined in our config.

## Decision

### One stateless command

`objectives:pick` takes everything the choice depends on and returns one pair.
The input needs no chunking and the output is a few bytes, so a session would
only add states to get wrong. It would also be harmful: sharing the slot would
let a pick destroy a `locations:*` or `population:*` session in progress, for
example one started from the debug console by the location marker tool.

Classes, flags and distances are sent rather than a finished weight, unlike in
population. There the weight is one number per location; here it depends on the
kind of objective as well, and that relation is what needs tests.

### Draw the kind first, then the location

Drawing both from one pool would tie the mix of objectives to the map. Most
locations are farms, where an officer has no business, so officers would be
rare. Drawing the kind first gives each an equal chance, and avoiding the
previous one guarantees variety.

Avoiding is a preference, not a rule: if the previous kind is the only possible
one it is repeated, because a repeated objective is better than none. The same
reasoning keeps far locations possible, only unlikely. The two hard limits are
the ones players would see as broken: an objective in a place that has one, and
an objective appearing in front of them.

Distance is measured to the nearest player, not to the players' centre. The
centre of a split team can be far from everyone or on top of nobody, so it
cannot tell whether a spawn would be seen.

Beyond the comfortable band the score falls exponentially, since the number of
locations grows with distance and would outweigh a gentler decay.

### One record with one state

Each objective is one HashMap with a single `state`, which only one function
writes and only while it is `ACTIVE`. An objective therefore cannot be both
active and completed, or end twice.

A separate function decides the state from the world without changing it. It is
polled rather than driven by event handlers, because cancellation (a deleted
target, a changed owner) raises no single event, and polling handles a target
whose locality moved to a headless client the same way as a local one. Intel
is the exception: what completes it is a player, not the target, so deliveries are
resolved in a step of their own.

The record outlives the objective until its entities are deleted, so the
location stays occupied while anything is left there.

### Objective groups join the population list

The bodyguard is added to `DynOps_population_Groups` and carries population's
tags. This is safe: population assigns the list once, before objectives start,
and never deletes a group from it. Objectives remove their own group again on
cleanup. If something else deletes the group, the objective is canceled like
any other whose target vanished.

### Intel is a laptop

The laptop stays usable after it was hacked, so a flash drive that is lost with
its carrier can be replaced. A document lying on the ground would be gone, and
the objective could not end.

A hacked laptop marks itself with a public variable, which needs nothing but the
engine on the client. That is the only addition to the intel addon.

### The server resolves deliveries

The server looks for living BLUFOR players who carry a flash drive inside a
marker, takes the drive and completes the oldest hacked objective, because drives
cannot be told apart. `DynOps_fnc_deliverIntel` is not used, so the client-side
assumption above does not apply to objectives.

A marker is all the mission has to provide, and unlike a trigger its absence can
be detected: intel objectives are then left out instead of being started without a
way to finish them.

Everything else that reaches a client is vanilla: the task framework and global
markers.

### Off by default

Every location belongs to EAST unless the mission says otherwise, so an addon
that started by itself would put tasks into every mission that loads it.

## Alternatives considered

- **A chunked `objectives:*` session**, like the other two protocols. Rejected
  for the reasons above.
- **Choosing in SQF.** Less wiring, but the scoring is what needs tuning, and
  tuning it safely needs tests that run without the game.
- **Precomputing a list of objectives at mission start.** It could not take the
  players' position or ownership changes into account.
- **A different flash drive class per objective.** It would identify each
  delivery exactly, but needs new item configs that every client must load.

## Consequences

- The extension cannot tell a location's side, only that SQF offered it.
  Filtering by owner stays in SQF, next to the ownership data.
- Players who hack two laptops and lose one flash drive complete the older
  objective, whichever laptop the drive came from.
- The bodyguard has no waypoints. Any added later must carry the waypoint name
  population uses for its own, or population will treat them as outside orders.
- The hack still runs on the client, so a mission that restricts `CfgRemoteExec`
  has to allow the commands it uses.
- Picks depend on where the players are, so a seed does not replay a whole
  mission.
