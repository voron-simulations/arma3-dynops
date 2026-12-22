use criterion::measurement::WallTime;
use criterion::{BenchmarkGroup, Criterion, criterion_group, criterion_main};
use dynops::geometry::{convex_hull, min_area_obb};
use dynops::locations::{DetectParams, detect};
use nalgebra::Vector2;
use std::hint::black_box;
use std::time::Duration;

const STRATIS: &str = include_str!("../data/objects.Stratis.txt");
const MALDEN: &str = include_str!("../data/objects.Malden.txt");
const ALTIS: &str = include_str!("../data/objects.Altis.txt");
const CHERNARUS2020: &str = include_str!("../data/objects.Chernarus2020.txt");
const TANOA: &str = include_str!("../data/objects.Tanoa.txt");
const LIVONIA: &str = include_str!("../data/objects.Livonia.txt");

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

fn bench_detect(c: &mut Criterion) {
    let mut group = c.benchmark_group("detect");
    let params = DetectParams::default();

    let stratis = parse(STRATIS);
    group.bench_function("stratis_332", |b| {
        b.iter(|| detect(black_box(&stratis), &params))
    });

    let malden = parse(MALDEN);
    group.bench_function("malden_2478", |b| {
        b.iter(|| detect(black_box(&malden), &params))
    });

    let altis = parse(ALTIS);
    group.sample_size(10);
    group.bench_function("altis_11771", |b| {
        b.iter(|| detect(black_box(&altis), &params))
    });

    shorten(&mut group);
    for (map, data) in [
        ("chernarus2020", CHERNARUS2020),
        ("tanoa", TANOA),
        ("livonia", LIVONIA),
    ] {
        let points = parse(data);
        let n = points.len();
        group.sample_size(if n > 5000 { 10 } else { 100 });
        group.bench_function(format!("{map}_{n}"), |b| {
            b.iter(|| detect(black_box(&points), &params))
        });
    }

    group.finish();
}

/// A synthetic "settlement": a compact, slightly irregular ring of points, the
/// shape `min_area_obb` is actually invoked on inside `detect`.
fn ring(n: usize, radius: f64) -> Vec<Vector2<f64>> {
    (0..n)
        .map(|i| {
            let theta = i as f64 / n as f64 * std::f64::consts::TAU;
            let r = radius * (1.0 + 0.1 * (i as f64 * 2.7).sin());
            Vector2::new(r * theta.cos(), r * theta.sin())
        })
        .collect()
}

/// A synthetic large settlement: `n` points spread uniformly over a rotated
/// 400x150m-radius ellipse. Unlike [`ring`], nearly all of them are interior, so
/// the hull has to discard them. Fixed-seed LCG, so every run sees the same points.
fn blob(n: usize) -> Vec<Vector2<f64>> {
    let mut state = 0x2545_F491_4F6C_DD1Du64;
    // Uniform in [0, 1): the shift leaves 31 bits.
    let mut next = || {
        state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        (state >> 33) as f64 / (1u64 << 31) as f64
    };
    let (sin, cos) = 0.6f64.sin_cos();
    (0..n)
        .map(|_| {
            let theta = next() * std::f64::consts::TAU;
            // The square root keeps the density uniform instead of piling up
            // points at the center.
            let r = next().sqrt();
            let (x, y) = (400.0 * r * theta.cos(), 150.0 * r * theta.sin());
            Vector2::new(x * cos - y * sin, x * sin + y * cos)
        })
        .collect()
}

fn bench_geometry(c: &mut Criterion) {
    let mut group = c.benchmark_group("geometry");

    for &n in &[10usize, 50, 200] {
        let points = ring(n, 50.0);
        group.bench_function(format!("convex_hull_{n}"), |b| {
            b.iter(|| convex_hull(black_box(&points)))
        });
        group.bench_function(format!("min_area_obb_{n}"), |b| {
            b.iter(|| min_area_obb(black_box(&points)))
        });
    }

    shorten(&mut group);
    for &n in &[1000usize, 5000] {
        let points = blob(n);
        group.bench_function(format!("convex_hull_blob_{n}"), |b| {
            b.iter(|| convex_hull(black_box(&points)))
        });
        group.bench_function(format!("min_area_obb_blob_{n}"), |b| {
            b.iter(|| min_area_obb(black_box(&points)))
        });
    }

    group.finish();
}

criterion_group!(benches, bench_detect, bench_geometry);
criterion_main!(benches);
