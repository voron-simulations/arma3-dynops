use criterion::measurement::WallTime;
use criterion::{BenchmarkGroup, Criterion, criterion_group, criterion_main};
use dynops::population::{Group, MAX_ASSIGNMENTS, plan};
use std::hint::black_box;
use std::time::Duration;

/// Altis' measured class histogram (786 farms, 217 hamlets, 61 villages, 23
/// towns, 19 cities) trimmed to a round 1100 locations, using the weights
/// `fnc_locationWeight` gives each class. Shuffled with a fixed-seed LCG so
/// heavy locations are scattered the way they are on a real map.
fn altis_like_weights() -> Vec<f64> {
    let classes = [(1.0, 786), (2.0, 217), (4.0, 61), (8.0, 23), (16.0, 13)];
    let mut weights: Vec<f64> = classes
        .iter()
        .flat_map(|&(weight, count)| std::iter::repeat_n(weight, count))
        .collect();
    let mut state = 0x2545_F491_4F6C_DD1Du64;
    for i in (1..weights.len()).rev() {
        state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        weights.swap(i, (state >> 33) as usize % (i + 1));
    }
    weights
}

/// A 20-group infantry catalogue (fireteams through platoons) shared by three
/// factions, 10/5/5, like a side with a main force and two smaller ones.
fn catalogue() -> Vec<Group> {
    const COSTS: [u32; 20] = [
        2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 8, 8, 9, 10, 11, 12, 14, 16, 18, 20,
    ];
    COSTS
        .iter()
        .enumerate()
        .map(|(i, &cost)| Group {
            faction: match i % 4 {
                0 | 1 => 0,
                2 => 1,
                _ => 2,
            },
            cost,
        })
        .collect()
}

/// The same 70/20/10 split of the side budget at every size.
fn faction_budgets(total: u32) -> [u32; 3] {
    let main = total * 7 / 10;
    let second = total * 2 / 10;
    [main, second, total - main - second]
}

/// Criterion's defaults cost well over 10 s per benchmark whatever the sample
/// size, which would push a full `cargo bench` past its 5 minute budget. Applies
/// to every later benchmark in `group`, so call it after the ones whose recorded
/// history was measured with the defaults.
fn shorten(group: &mut BenchmarkGroup<'_, WallTime>) {
    group
        .warm_up_time(Duration::from_millis(500))
        .measurement_time(Duration::from_secs(1))
        .nresamples(10_000);
}

fn bench_plan(c: &mut Criterion) {
    let mut group = c.benchmark_group("population_plan");
    let weights = altis_like_weights();
    assert_eq!(weights.len(), 1100);
    let groups = catalogue();

    for &total in &[500u32, 5000] {
        let budgets = faction_budgets(total);
        group.bench_function(
            format!("locations_1100_groups_20_factions_3_budget_{total}"),
            |b| {
                b.iter(|| {
                    plan(
                        black_box(&weights),
                        black_box(&budgets),
                        black_box(&groups),
                        42,
                    )
                })
            },
        );
    }

    let cheapest = groups.iter().map(|g| g.cost).min();
    assert_eq!(cheapest, Some(2));

    shorten(&mut group);
    group.sample_size(50);

    // Pool-heavy: every location's share is 1 point, below the cheapest group,
    // so the local pass places nothing and the pool pass spends the whole budget.
    let equal_weights = vec![1.0; 5000];
    let budgets = faction_budgets(5000);
    group.bench_function(
        "locations_5000_equal_weight_groups_20_factions_3_budget_5000",
        |b| {
            b.iter(|| {
                plan(
                    black_box(&equal_weights),
                    black_box(&budgets),
                    black_box(&groups),
                    42,
                )
            })
        },
    );

    // The same catalogue, with its groups dealt out over ten equal factions.
    let ten_factions: Vec<Group> = groups
        .iter()
        .enumerate()
        .map(|(i, group)| Group {
            faction: i % 10,
            cost: group.cost,
        })
        .collect();
    let budgets = [500u32; 10];
    group.bench_function("locations_1100_groups_20_factions_10_budget_5000", |b| {
        b.iter(|| {
            plan(
                black_box(&weights),
                black_box(&budgets),
                black_box(&ten_factions),
                42,
            )
        })
    });

    // The largest total budget `plan` accepts with this catalogue: at 2 points
    // for the cheapest group, the worst case is exactly `MAX_ASSIGNMENTS`.
    let budgets = faction_budgets(200_000);
    assert_eq!(budgets.iter().sum::<u32>() as usize / 2, MAX_ASSIGNMENTS);
    assert!(plan(&weights, &budgets, &groups, 42).is_ok());
    group.sample_size(10);
    group.bench_function("locations_1100_groups_20_factions_3_budget_200000", |b| {
        b.iter(|| {
            plan(
                black_box(&weights),
                black_box(&budgets),
                black_box(&groups),
                42,
            )
        })
    });

    group.finish();
}

criterion_group!(benches, bench_plan);
criterion_main!(benches);
