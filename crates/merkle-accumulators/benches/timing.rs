//! Times the append, the root and the membership paths of both accumulators with keccak256 node hashes.

use std::hint::black_box;

use alloy_primitives::{B256, keccak256};
use criterion::{BenchmarkId, Criterion, Throughput, criterion_group, criterion_main};
use merkle_accumulators::{GrowingDepthMerkleTree, MembershipPath, MerkleMountainBelt};

/// The leaf counts, as powers of two, after which the root and the paths are timed.
const LEAF_COUNT_EXPONENTS: [u32; 6] = [4, 8, 12, 16, 20, 24];

/// The number of leaves, as a power of two, that one append adds to the accumulator without leaves.
const APPEND_SIZE_EXPONENT: u32 = 16;

/// The operations of both accumulators, so that one function times both.
trait Accumulator: Default {
    const NAME: &'static str;

    fn append(&mut self, leaves: &[B256]);
    fn root(&self) -> B256;
    fn path(&self, index: u64) -> MembershipPath;
}

impl Accumulator for MerkleMountainBelt {
    const NAME: &'static str = "merkle-mountain-belt";

    fn append(&mut self, leaves: &[B256]) {
        self.append(leaves)
            .expect("the append does not go past the maximum leaf count");
    }

    fn root(&self) -> B256 {
        self.root()
    }

    fn path(&self, index: u64) -> MembershipPath {
        self.path(index).expect("the index is below the leaf count")
    }
}

impl Accumulator for GrowingDepthMerkleTree {
    const NAME: &'static str = "growing-depth-merkle-tree";

    fn append(&mut self, leaves: &[B256]) {
        self.append(leaves).expect("no leaf is the empty leaf");
    }

    fn root(&self) -> B256 {
        self.root()
    }

    fn path(&self, index: u64) -> MembershipPath {
        self.path(index).expect("the index is below the leaf count")
    }
}

/// Returns `count` distinct leaves, none of which is the empty leaf.
fn leaves(count: u64) -> Vec<B256> {
    (0..count)
        .map(|index| keccak256(index.to_be_bytes()))
        .collect()
}

fn time<A: Accumulator>(criterion: &mut Criterion) {
    let mut group = criterion.benchmark_group(A::NAME);

    let appended = leaves(1 << APPEND_SIZE_EXPONENT);
    group.throughput(Throughput::Elements(appended.len() as u64));
    group.bench_function(
        BenchmarkId::new("append", format!("2^{APPEND_SIZE_EXPONENT}")),
        |bencher| {
            bencher.iter(|| {
                let mut accumulator = A::default();
                accumulator.append(black_box(&appended));
                accumulator
            });
        },
    );

    group.throughput(Throughput::Elements(1));
    for exponent in LEAF_COUNT_EXPONENTS {
        let leaf_count = 1 << exponent;
        let mut accumulator = A::default();
        accumulator.append(&leaves(leaf_count));
        let parameter = format!("2^{exponent}");

        group.bench_function(BenchmarkId::new("root", &parameter), |bencher| {
            bencher.iter(|| black_box(&accumulator).root());
        });

        group.bench_function(
            BenchmarkId::new("path-of-the-newest-leaf", &parameter),
            |bencher| {
                bencher.iter(|| black_box(&accumulator).path(leaf_count - 1));
            },
        );

        group.bench_function(
            BenchmarkId::new("path-of-the-oldest-leaf", &parameter),
            |bencher| {
                bencher.iter(|| black_box(&accumulator).path(0));
            },
        );
    }

    group.finish();
}

criterion_group!(
    benches,
    time::<MerkleMountainBelt>,
    time::<GrowingDepthMerkleTree>
);
criterion_main!(benches);
