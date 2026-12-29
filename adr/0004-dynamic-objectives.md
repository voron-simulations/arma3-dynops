# 4. Dynamic objectives at enemy-owned locations

## Status

Accepted

## Context

Location detection (ADR 0001) and population (ADR 0002) produce a map full of
settlements held by AI, but give the players no reason to visit any of them.
Objectives have to keep appearing for as long as the mission runs, at places
that suit them and that the players can reach.

Three facts constrain the design:

- Objectives are chosen while the mission is being played. Locations and
  population use the extension once, at the start, through one shared session.
- `callExtension` caps what a call returns at 10240 bytes, but not what is sent
  to it (<https://community.bistudio.com/wiki/callExtension>). One line per
  location is about 6 KB for Tanoa's 417 locations and 15 KB for Altis' 1106.
- The intel addon already lets players hack a laptop for a flash drive and cash
  flash drives in for points, but nothing on the server learned of either.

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
is the exception, as delivery happens on a client and arrives as an event.

The record outlives the objective until its entities are deleted, so the
location stays occupied while anything is left there.

### Objective groups join the population list

The bodyguard is added to `DynOps_population_Groups` and carries population's
tags. This is safe: population assigns the list once, before objectives start,
and does not read it afterwards. Objectives remove their own group again on
cleanup. If something else deletes the group, the objective is canceled like
any other whose target vanished.

### Intel is a laptop

The laptop stays usable after it was hacked, so a flash drive that is lost with
its carrier can be replaced. A document lying on the ground would be gone, and
the objective could not end.

The intel addon gains two events, for a hacked laptop and for a delivery, and
stays unaware of objectives. A delivery completes the oldest hacked objective,
because items cannot be told apart.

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
- Intel objectives depend on a delivery trigger that only the mission can
  place, and the addon cannot detect that it is missing.
- Picks depend on where the players are, so a seed does not replay a whole
  mission.
