use criterion::{Criterion, criterion_group, criterion_main};
use dynops::locations::LocationClass;
use dynops::objectives::{Candidate, Distance, Kind, KindSet, pick};
use std::hint::black_box;

/// Altis' measured class mix (see adr/0001-location-detection.md), repeated up
/// to `count` and spread over 0-20km from the players.
fn candidates(count: usize) -> Vec<Candidate> {
    let classes = [
        (LocationClass::Farm, 786),
        (LocationClass::Hamlet, 217),
        (LocationClass::Village, 61),
        (LocationClass::Town, 23),
        (LocationClass::City, 19),
    ];
    let mix: Vec<LocationClass> = classes
        .iter()
        .flat_map(|&(class, count)| std::iter::repeat_n(class, count))
        .collect();
    (0..count)
        .filter_map(|i| {
            Some(Candidate {
                // Coprime strides scatter classes and distances without an RNG.
                class: mix[i * 401 % mix.len()],
                military: i % 40 == 0,
                airport: i % 200 == 0,
                occupied: i % 300 == 0,
                distance: Distance::new((i * 7919 % 20_000) as f64)?,
            })
        })
        .collect()
}

/// The same candidates as `objectives:pick` receives them.
fn lines(candidates: &[Candidate], count: usize) -> String {
    (0..count)
        .zip(candidates)
        .map(|(i, c)| {
            format!(
                "{},{},{},{},{}\r\n",
                c.class.index(),
                u8::from(c.military),
                u8::from(c.airport),
                u8::from(c.occupied),
                i * 7919 % 20_000
            )
        })
        .collect()
}

fn bench_objectives(c: &mut Criterion) {
    let mut group = c.benchmark_group("objectives");
    let kinds: KindSet = Kind::ALL.into_iter().collect();

    for count in [400usize, 1100] {
        let candidates = candidates(count);
        assert_eq!(candidates.len(), count);
        group.bench_function(format!("pick_{count}"), |b| {
            b.iter(|| pick(black_box(&candidates), kinds, Some(Kind::Hvt), 42))
        });

        // Parsing is part of every call, and costs more than the choice.
        let text = lines(&candidates, count);
        assert!(text.lines().all(|line| line.parse::<Candidate>().is_ok()));
        group.bench_function(format!("parse_{count}"), |b| {
            b.iter(|| {
                black_box(&text)
                    .lines()
                    .map(str::parse::<Candidate>)
                    .collect::<Result<Vec<_>, _>>()
            })
        });
    }

    group.finish();
}

criterion_group!(benches, bench_objectives);
criterion_main!(benches);
