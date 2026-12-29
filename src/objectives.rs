//! Choice of the next objective: which location, and what to do there.
//!
//! Pure logic behind the `objectives:pick` extension command. SQF describes
//! the enemy-held locations and the extension answers with one location and
//! one objective kind. See docs/objectives.md for the design.

use crate::locations::LocationClass;
use crate::rng::Rng;
use anyhow::{Context as _, bail, ensure};
use std::str::FromStr;

/// Closer than this to a player a location is never picked: its entities would
/// appear in plain sight. Same as `MIN_PLAYER_DISTANCE` in `addons/objectives`,
/// which checks the final spawn position.
pub const MIN_DISTANCE: f64 = 300.0;
/// From here to [`FAR_DISTANCE`] distance does not matter.
pub const NEAR_DISTANCE: f64 = 1000.0;
/// Beyond this the weight halves every [`FAR_HALVING`] metres.
pub const FAR_DISTANCE: f64 = 4000.0;
pub const FAR_HALVING: f64 = 1000.0;

/// What the players have to do. The index is the wire format and is shared
/// with `addons/objectives`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    Destroy,
    Hvt,
    Intel,
}

impl Kind {
    pub const ALL: [Kind; 3] = [Kind::Destroy, Kind::Hvt, Kind::Intel];

    pub fn index(self) -> u8 {
        match self {
            Kind::Destroy => 0,
            Kind::Hvt => 1,
            Kind::Intel => 2,
        }
    }

    pub fn from_index(index: u8) -> Option<Self> {
        Self::ALL.into_iter().find(|kind| kind.index() == index)
    }
}

/// The kinds a mission allows. A set, so listing a kind twice cannot make it
/// twice as likely.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct KindSet([bool; Kind::ALL.len()]);

impl KindSet {
    pub fn contains(self, kind: Kind) -> bool {
        self.0[usize::from(kind.index())]
    }
}

impl FromIterator<Kind> for KindSet {
    fn from_iter<I: IntoIterator<Item = Kind>>(kinds: I) -> Self {
        let mut set = Self::default();
        for kind in kinds {
            set.0[usize::from(kind.index())] = true;
        }
        set
    }
}

/// Metres from the nearest player to the edge of a location's box, 0 inside it.
/// Not to its centre: a target may be placed anywhere in the box. Only finite, non-negative values exist, so
/// the scoring never has to consider NaN.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Distance(f64);

impl Distance {
    pub fn new(metres: f64) -> Option<Self> {
        (metres.is_finite() && metres >= 0.0).then_some(Self(metres))
    }
}

/// One enemy-held location, reduced to what the choice depends on.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Candidate {
    pub class: LocationClass,
    pub military: bool,
    pub airport: bool,
    /// Not available: an objective is active here, its leftovers are not cleaned
    /// up yet, or spawning one just failed.
    pub occupied: bool,
    pub distance: Distance,
}

/// `location` indexes the `candidates` slice handed to [`pick`].
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Pick {
    pub location: usize,
    pub kind: Kind,
}

/// How much a location's distance speaks for it, from 0 (never) to 1.
fn distance_score(Distance(metres): Distance) -> f64 {
    /// Score right at [`MIN_DISTANCE`], where the ramp up to 1 starts.
    const AT_MINIMUM: f64 = 0.1;
    /// Stops the decay before it underflows to 0, which would turn "unlikely"
    /// into "never" for a distant only choice.
    const MAX_HALVINGS: f64 = 100.0;

    if metres < MIN_DISTANCE {
        0.0
    } else if metres < NEAR_DISTANCE {
        let progress = (metres - MIN_DISTANCE) / (NEAR_DISTANCE - MIN_DISTANCE);
        AT_MINIMUM + (1.0 - AT_MINIMUM) * progress
    } else if metres <= FAR_DISTANCE {
        1.0
    } else {
        // Exponential, because the number of locations grows with distance: a
        // gentler decay would let the far side of the map win by numbers.
        0.5f64.powf(((metres - FAR_DISTANCE) / FAR_HALVING).min(MAX_HALVINGS))
    }
}

/// How well a kind of objective fits a place, 0 meaning not at all. The bonuses
/// are added rather than multiplied so a two-building military outpost, which
/// is a `Farm` by size, can still host an officer.
fn suitability(kind: Kind, candidate: &Candidate) -> f64 {
    use LocationClass::{City, Farm, Hamlet, Town, Village};
    let by_class = match (kind, candidate.class) {
        (Kind::Destroy, Farm) => 2.0,
        (Kind::Destroy, Hamlet) => 3.0,
        (Kind::Destroy, Village) => 4.0,
        (Kind::Destroy, Town) => 2.0,
        (Kind::Destroy, City) => 1.0,
        (Kind::Hvt, Farm) => 0.0,
        (Kind::Hvt, Hamlet) => 1.0,
        (Kind::Hvt, Village) => 2.0,
        (Kind::Hvt, Town | City) => 4.0,
        (Kind::Intel, Farm | Hamlet) => 1.0,
        (Kind::Intel, Village) => 2.0,
        (Kind::Intel, Town | City) => 3.0,
    };
    let military = match kind {
        Kind::Hvt => 6.0,
        Kind::Destroy | Kind::Intel => 4.0,
    };
    by_class
        + if candidate.military { military } else { 0.0 }
        + if candidate.airport { 2.0 } else { 0.0 }
}

fn weight(kind: Kind, candidate: &Candidate) -> f64 {
    if candidate.occupied {
        0.0
    } else {
        distance_score(candidate.distance) * suitability(kind, candidate)
    }
}

/// Draws an index in proportion to `weights`, which must have a positive sum.
fn draw_weighted(rng: &mut Rng, weights: &[f64]) -> Option<usize> {
    let ticket = rng.unit() * weights.iter().sum::<f64>();
    let mut passed = 0.0;
    weights
        .iter()
        .position(|&w| {
            passed += w;
            ticket < passed
        })
        // Only reachable for a sum so small that the ticket rounds up to it.
        .or_else(|| weights.iter().rposition(|&w| w > 0.0))
}

/// Chooses the next objective, or `None` when no enabled kind has an eligible
/// location.
///
/// The kind is drawn first, uniformly, and then a location by weight for that
/// kind. Drawing both together would tie the mix of kinds to the map: farms
/// outnumber towns by far, so officers would be rare. `previous` is avoided
/// unless it is the only kind possible. A pure function of its arguments.
pub fn pick(
    candidates: &[Candidate],
    enabled: KindSet,
    previous: Option<Kind>,
    seed: u64,
) -> Option<Pick> {
    let mut possible: Vec<(Kind, Vec<f64>)> = Kind::ALL
        .into_iter()
        .filter(|&kind| enabled.contains(kind))
        .map(|kind| (kind, candidates.iter().map(|c| weight(kind, c)).collect()))
        .filter(|(_, weights): &(Kind, Vec<f64>)| weights.iter().any(|&w| w > 0.0))
        .collect();
    if possible.len() > 1 {
        possible.retain(|&(kind, _)| Some(kind) != previous);
    }
    if possible.is_empty() {
        return None;
    }

    let mut rng = Rng::new(seed);
    let (kind, weights) = &possible[rng.below(possible.len() as u64) as usize];
    draw_weighted(&mut rng, weights).map(|location| Pick {
        location,
        kind: *kind,
    })
}

fn parse_flag(text: &str, name: &str) -> anyhow::Result<bool> {
    match text {
        "0" => Ok(false),
        "1" => Ok(true),
        _ => bail!("bad {name} flag {text:?}, expected 0 or 1"),
    }
}

/// One candidate line: `class,military,airport,occupied,distance`.
impl FromStr for Candidate {
    type Err = anyhow::Error;

    fn from_str(line: &str) -> Result<Self, Self::Err> {
        let fields: Vec<&str> = line.split(',').map(str::trim).collect();
        let [class, military, airport, occupied, distance] = fields[..] else {
            bail!("expected \"class,military,airport,occupied,distance\", got {line:?}");
        };
        Ok(Self {
            class: class
                .parse()
                .ok()
                .and_then(LocationClass::from_index)
                .with_context(|| format!("bad location class {class:?}"))?,
            military: parse_flag(military, "military")?,
            airport: parse_flag(airport, "airport")?,
            occupied: parse_flag(occupied, "occupied")?,
            distance: distance
                .parse()
                .ok()
                .and_then(Distance::new)
                .with_context(|| format!("bad distance {distance:?}"))?,
        })
    }
}

/// A comma-separated list of kind indices; empty means no kind.
impl FromStr for KindSet {
    type Err = anyhow::Error;

    fn from_str(list: &str) -> Result<Self, Self::Err> {
        if list.trim().is_empty() {
            return Ok(Self::default());
        }
        list.split(',')
            .map(|index| {
                index
                    .trim()
                    .parse()
                    .ok()
                    .and_then(Kind::from_index)
                    .with_context(|| format!("bad objective kind {index:?}"))
            })
            .collect()
    }
}

/// Parses the previous kind as SQF sends it, `-1` standing for "none yet"
/// because SQF has no optional numbers.
pub fn parse_previous(index: i64) -> anyhow::Result<Option<Kind>> {
    if index == -1 {
        return Ok(None);
    }
    let kind = u8::try_from(index).ok().and_then(Kind::from_index);
    ensure!(kind.is_some(), "bad previous objective kind {index}");
    Ok(kind)
}

#[cfg(test)]
mod tests {
    use super::*;

    const SEEDS: u64 = 2000;

    fn at(class: LocationClass, metres: f64) -> Candidate {
        Candidate {
            class,
            military: false,
            airport: false,
            occupied: false,
            distance: Distance::new(metres).expect("test distances are valid"),
        }
    }

    fn all() -> KindSet {
        Kind::ALL.into_iter().collect()
    }

    fn only(kind: Kind) -> KindSet {
        [kind].into_iter().collect()
    }

    /// How often each candidate is picked for `kind` over many seeds.
    fn tally(candidates: &[Candidate], kind: Kind) -> Vec<usize> {
        let mut counts = vec![0; candidates.len()];
        for seed in 0..SEEDS {
            let pick = pick(candidates, only(kind), None, seed).expect("something is eligible");
            assert_eq!(pick.kind, kind);
            counts[pick.location] += 1;
        }
        counts
    }

    // --- nothing to pick ---

    #[test]
    fn nothing_is_picked_without_candidates_or_kinds() {
        assert_eq!(pick(&[], all(), None, 1), None);
        let village = [at(LocationClass::Village, 2000.0)];
        assert_eq!(pick(&village, KindSet::default(), None, 1), None);
    }

    #[test]
    fn occupied_locations_are_never_picked() {
        let mut candidates = [at(LocationClass::Village, 2000.0); 3];
        candidates[0].occupied = true;
        candidates[2].occupied = true;
        for seed in 0..SEEDS {
            let pick = pick(&candidates, all(), None, seed).expect("one is free");
            assert_eq!(pick.location, 1);
        }
        candidates[1].occupied = true;
        assert_eq!(pick(&candidates, all(), None, 1), None);
    }

    #[test]
    fn locations_in_sight_of_a_player_are_never_picked() {
        let close = at(LocationClass::Village, MIN_DISTANCE - 1.0);
        assert_eq!(pick(&[close], all(), None, 1), None);
        let edge = at(LocationClass::Village, MIN_DISTANCE);
        assert!(pick(&[edge], all(), None, 1).is_some());
    }

    // --- distance ---

    #[test]
    fn the_comfortable_band_beats_both_too_close_and_too_far() {
        let counts = tally(
            &[
                at(LocationClass::Village, 400.0),
                at(LocationClass::Village, 2500.0),
                at(LocationClass::Village, 9000.0),
            ],
            Kind::Destroy,
        );
        assert!(counts[1] > 3 * counts[0], "{counts:?}");
        assert!(counts[1] > 10 * counts[2], "{counts:?}");
    }

    #[test]
    fn distance_does_not_matter_inside_the_band() {
        let counts = tally(
            &[
                at(LocationClass::Village, NEAR_DISTANCE),
                at(LocationClass::Village, FAR_DISTANCE),
            ],
            Kind::Destroy,
        );
        let share = counts[0] as f64 / SEEDS as f64;
        assert!((0.45..0.55).contains(&share), "{counts:?}");
    }

    #[test]
    fn a_very_distant_location_is_still_picked_when_it_is_the_only_one() {
        for metres in [30_000.0, 1e7, f64::MAX] {
            let far = at(LocationClass::Village, metres);
            assert!(pick(&[far], all(), None, 1).is_some(), "{metres}");
        }
    }

    // --- suitability ---

    #[test]
    fn officers_prefer_towns_and_military_sites_and_avoid_farms() {
        let mut base = at(LocationClass::Farm, 2000.0);
        base.military = true;
        let candidates = [
            at(LocationClass::Farm, 2000.0),
            at(LocationClass::Hamlet, 2000.0),
            at(LocationClass::Town, 2000.0),
            base,
        ];
        let counts = tally(&candidates, Kind::Hvt);
        assert_eq!(counts[0], 0, "{counts:?}");
        assert!(counts[2] > 2 * counts[1], "{counts:?}");
        assert!(counts[3] > 2 * counts[1], "{counts:?}");
    }

    #[test]
    fn assets_prefer_villages_to_cities() {
        let candidates = [
            at(LocationClass::Village, 2000.0),
            at(LocationClass::City, 2000.0),
        ];
        let counts = tally(&candidates, Kind::Destroy);
        assert!(counts[0] > 2 * counts[1], "{counts:?}");
    }

    #[test]
    fn airports_attract_every_kind() {
        let mut airport = at(LocationClass::Hamlet, 2000.0);
        airport.airport = true;
        let candidates = [at(LocationClass::Hamlet, 2000.0), airport];
        for kind in Kind::ALL {
            let counts = tally(&candidates, kind);
            assert!(counts[1] > counts[0], "{kind:?}: {counts:?}");
        }
    }

    // --- kind ---

    #[test]
    fn a_kind_is_not_repeated_while_another_is_possible() {
        let candidates = [at(LocationClass::Village, 2000.0); 4];
        for previous in Kind::ALL {
            for seed in 0..SEEDS {
                let pick = pick(&candidates, all(), Some(previous), seed).expect("eligible");
                assert_ne!(pick.kind, previous);
            }
        }
    }

    #[test]
    fn a_kind_is_repeated_rather_than_leaving_the_players_idle() {
        let village = [at(LocationClass::Village, 2000.0)];
        let pick_one = pick(&village, only(Kind::Intel), Some(Kind::Intel), 1);
        assert_eq!(pick_one.map(|p| p.kind), Some(Kind::Intel));

        // An officer cannot be placed on a farm, so the other enabled kind is
        // the only one possible although it was the previous one.
        let farm = [at(LocationClass::Farm, 2000.0)];
        let kinds = [Kind::Destroy, Kind::Hvt].into_iter().collect();
        for seed in 0..100 {
            let pick = pick(&farm, kinds, Some(Kind::Destroy), seed).expect("eligible");
            assert_eq!(pick.kind, Kind::Destroy);
        }
    }

    #[test]
    fn kinds_are_equally_likely_whatever_locations_dominate_the_map() {
        // Mostly farms, as on a real map: weighing kinds by their suitable
        // locations would make officers rare.
        let mut candidates = vec![at(LocationClass::Farm, 2000.0); 50];
        candidates.push(at(LocationClass::Town, 2000.0));
        let mut counts = [0usize; 3];
        for seed in 0..SEEDS {
            let pick = pick(&candidates, all(), None, seed).expect("eligible");
            counts[usize::from(pick.kind.index())] += 1;
        }
        for count in counts {
            let share = count as f64 / SEEDS as f64;
            assert!((0.28..0.39).contains(&share), "{counts:?}");
        }
    }

    #[test]
    fn disabled_kinds_are_never_picked() {
        let candidates = [at(LocationClass::Town, 2000.0); 2];
        let kinds: KindSet = [Kind::Destroy, Kind::Intel].into_iter().collect();
        for seed in 0..SEEDS {
            let pick = pick(&candidates, kinds, None, seed).expect("eligible");
            assert_ne!(pick.kind, Kind::Hvt);
        }
    }

    // --- determinism ---

    #[test]
    fn the_same_input_gives_the_same_pick_and_seeds_differ() {
        let candidates = vec![at(LocationClass::Village, 2000.0); 100];
        let run = |seed| pick(&candidates, all(), None, seed);
        assert!((0..50).all(|seed| run(seed) == run(seed)));

        // SQF numbers its picks with consecutive seeds, so those in particular
        // must not land on the same few locations.
        let mut locations: Vec<usize> = (0..50).filter_map(run).map(|p| p.location).collect();
        locations.sort_unstable();
        locations.dedup();
        assert!(locations.len() > 25, "{locations:?}");
    }

    // --- parsing ---

    #[test]
    fn candidate_lines_parse() {
        let parsed: Candidate = "3,1,0,1,1250.5".parse().expect("valid");
        let expected = Candidate {
            class: LocationClass::Town,
            military: true,
            airport: false,
            occupied: true,
            distance: Distance::new(1250.5).expect("valid"),
        };
        assert_eq!(parsed, expected);
        assert_eq!(
            " 3, 1 ,0,1 , 1250.5 ".parse::<Candidate>().ok(),
            Some(expected)
        );
    }

    #[test]
    fn bad_candidate_lines_name_the_problem() {
        for (line, needle) in [
            ("", "class,military"),
            ("1,0,0,0", "class,military"),
            ("1,0,0,0,5,6", "class,military"),
            ("5,0,0,0,10", "class"),
            ("x,0,0,0,10", "class"),
            ("1,2,0,0,10", "military"),
            ("1,0,true,0,10", "airport"),
            ("1,0,0,,10", "occupied"),
            ("1,0,0,0,-1", "distance"),
            ("1,0,0,0,NaN", "distance"),
            ("1,0,0,0,inf", "distance"),
            ("1,0,0,0,far", "distance"),
        ] {
            let error = line.parse::<Candidate>().expect_err(line).to_string();
            assert!(error.contains(needle), "{line:?} -> {error}");
        }
    }

    #[test]
    fn kind_lists_parse() {
        assert_eq!("0,1,2".parse::<KindSet>().ok(), Some(all()));
        assert_eq!(" 1 , 1".parse::<KindSet>().ok(), Some(only(Kind::Hvt)));
        assert_eq!("".parse::<KindSet>().ok(), Some(KindSet::default()));
        for bad in ["3", "0,,1", "hvt", "-1"] {
            assert!(bad.parse::<KindSet>().is_err(), "{bad}");
        }
    }
}
