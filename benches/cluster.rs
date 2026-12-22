use criterion::measurement::WallTime;
use criterion::{BenchmarkGroup, Criterion, criterion_group, criterion_main};
use dynops::cluster::{EPSILON, MIN_POINTS, cluster};
use dynops::kdtree::KdTree;
use nalgebra::Vector2;
use std::hint::black_box;
use std::time::Duration;

const STRATIS: &str = include_str!("../data/objects.Stratis.txt");
const MALDEN: &str = include_str!("../data/objects.Malden.txt");
const ALTIS: &str = include_str!("../data/objects.Altis.txt");

/// The `eps` schedule `locations::detect` walks with its default parameters
/// (100 * 0.7^k), each with its spelling in benchmark IDs.
const DETECT_EPS: [(f64, &str); 4] = [(100.0, "100"), (70.0, "70"), (49.0, "49"), (34.3, "34_3")];

fn parse(data: &str) -> Vec<Vector2<f64>> {
    data.lines()
        .filter(|line| !line.is_empty())
        .filter_map(|line| line.split_once(','))
        .filter_map(|(x, y)| Some(Vector2::new(x.parse().ok()?, y.parse().ok()?)))
        .collect()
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

fn bench_dbscan(c: &mut Criterion) {
    let mut group = c.benchmark_group("dbscan");

    let stratis = parse(STRATIS);
    group.bench_function("stratis_332", |b| {
        b.iter(|| cluster(EPSILON, MIN_POINTS, black_box(&stratis)))
    });

    let malden = parse(MALDEN);
    group.bench_function("malden_2478", |b| {
        b.iter(|| cluster(EPSILON, MIN_POINTS, black_box(&malden)))
    });

    let altis = parse(ALTIS);
    group.sample_size(10);
    group.bench_function("altis_11771", |b| {
        b.iter(|| cluster(EPSILON, MIN_POINTS, black_box(&altis)))
    });

    // What `detect` runs: with `min_points` = 2, DBSCAN is plain connected
    // components at radius eps.
    shorten(&mut group);
    for (eps, id) in DETECT_EPS {
        group.bench_function(format!("components_altis_11771_eps_{id}"), |b| {
            b.iter(|| cluster(black_box(eps), 2, black_box(&altis)))
        });
    }

    group.finish();
}

fn bench_kdtree(c: &mut Criterion) {
    let mut group = c.benchmark_group("kdtree");

    let altis = parse(ALTIS);

    group.bench_function("build_altis_11771", |b| {
        b.iter(|| KdTree::build(black_box(&altis)))
    });

    let tree = KdTree::build(&altis);
    // A fixed batch of queries against every point in the map, eps-sized radius.
    group.bench_function("within_altis_11771", |b| {
        b.iter(|| {
            let mut out = Vec::new();
            for &point in black_box(&altis) {
                out.clear();
                tree.within(point, EPSILON, &mut out);
            }
        })
    });

    // The same batch at each radius `detect` queries with.
    shorten(&mut group);
    group.sample_size(10);
    for (eps, id) in DETECT_EPS {
        group.bench_function(format!("within_altis_11771_r{id}"), |b| {
            b.iter(|| {
                let mut out = Vec::new();
                let radius = black_box(eps);
                for &point in black_box(&altis) {
                    out.clear();
                    tree.within(point, radius, &mut out);
                }
            })
        });
    }

    group.finish();
}

criterion_group!(benches, bench_dbscan, bench_kdtree);
criterion_main!(benches);
