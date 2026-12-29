# 3. Ownership rules, and groups that can be frozen and taken over

## Status

Accepted

## Context

ADR 0002 gives every location one default owner and lets editor markers
override it. A mission where one side holds the towns and bases and another the
countryside would need a marker on nearly every settlement: Tanoa has 417
detections.

The spawned groups also have two needs that conflict with keeping them in
place. Hundreds of AI are only affordable if those far from the players are
frozen. And a group must obey when something else gives it an order, be it
Zeus, a commander mod or a mission script, although it may be frozen, or
garrisoned with its pathing disabled.

## Decision

### Rules by kind of location

`dynops_locations_ownerRules` sits between the default owner and the markers.
It is an ordered list of `[[kind, ...], side]`, where a kind is one of the five
size classes, `military` or `airport`, and a rule applies to a location that is
any of its kinds:

```sqf
dynops_locations_defaultOwner = "GUER";
dynops_locations_ownerRules = [[["military", "airport", "Town", "City"], "EAST"]];
```

The principle is the same within and between the layers: the later one wins.
Unset, the variable changes nothing.

A rule with a misspelt kind or side is logged and ignored as a whole. Applying
its valid part would give a map that is almost right, which is harder to notice
than one that is plainly wrong.

The rules are evaluated in SQF, although ADR 0001 keeps decisions in the
extension. Each location is looked up on its own in a short list, with nothing
to tune, and the default and the markers around this layer are SQF already. A
session command would mean more marshalling than logic.

### A site is a zone, not a point

Rules by kind need `isAirport` and `isMilitary` to be right. Testing whether the
centre of an airfield lies inside a detection's box fails for all five airfields
of Tanoa, because the centre is a runway and detections are clusters of
buildings. A location now has the flag if its box, grown by the site's radius,
contains the site's centre, that is, if the two areas touch. This slightly
over-reaches at the corners, which only pulls in a building cluster next to the
runway.

Military sites are recognised by the class name of the map location as well as
by its displayed text. The text is localised and need not say "military":
Tanoa's `MilitaryBase01` is displayed as "training base".

Both flags also raise a location's population weight, so airfields and bases
draw more groups than they did.

### Dynamic Simulation

Every spawned group is opted in to Arma's Dynamic Simulation, and the `dynsim`
addon switches the system on. Groups wake within 1000 m by default, twice
Arma's own default, which is within sight and rifle range in open country. The
mission variable `dynops_dynsim_groupDistance` overrides it. Units placed by the
mission maker are not opted in.

### Release on an order from elsewhere

DynOps names every waypoint it places. Every five seconds the server looks
through the populated groups for a waypoint with another name. That is somebody
else's order, and the group is released: pathing is enabled, `doStop` ended,
Dynamic Simulation turned off for the group, and DynOps' own waypoints removed,
since a cycling patrol would never get to an order appended behind it. The
variable `dynops_population_Released` marks the group, and nothing in DynOps may
give it a task again.

Release is permanent. DynOps cannot tell a finished order from one whose next
leg is still to come, and a group that went back to its garrison would be
fighting its commander.

## Alternatives considered

- **First matching rule wins.** Common in firewalls, but markers already let
  the later one win, and two conventions in one feature invite mistakes.
- **An event instead of polling.** Arma has none for an added waypoint. The one
  for Zeus placing a waypoint covers Zeus only.
- **Comparing with a recorded list of waypoints.** It needs the list kept in
  step with everything that may legitimately touch a waypoint. A name travels
  with the waypoint itself.
- **A function other mods call to take a group over.** They would have to know
  about DynOps, and Zeus and existing scripts do not.

## Consequences

- An ordered garrison can take up to five seconds to move.
- Orders that leave no waypoint, such as `doMove`, do not release a group.
- A released group is simulated for the rest of the mission, so a commander who
  orders every group gives up the savings.
- Release assumes that groups stay local to the server. Groups moved to a
  headless client would need it to run there.
