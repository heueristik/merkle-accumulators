//! Compares the root after the leaves of the code of the paper with the roots that the authors publish in
//! `src/cached-keccak-roots.edn` of <https://github.com/w3f/merkle-mountain-belt-clj> at commit 2290ed7.

mod common;

use alloy_primitives::{B256, b256};
use merkle_accumulators::MerkleMountainBelt;
use rstest::rstest;

use common::leaf;

/// The leaves of one append, so that only the belt holds all leaves.
const BATCH_SIZE: usize = 1 << 14;

#[rstest]
#[case::one_hundred_thousand_leaves(
    100_000,
    b256!("0x63f928832b17f4e4498af4f5bf6b9fdd84c54d5c46e92f41477b5bfc5d11ab1f")
)]
#[case::one_million_leaves(
    1_000_000,
    b256!("0xc5a99416e6d27839d9080188a04e31052e697b2e0c0d5a0ab508c790cfc64a30")
)]
#[case::five_million_leaves(
    5_000_000,
    b256!("0xe3cc2f6bdf90d4c2be24a3c3a10f7c8b327b002d56b0c18457ef342a1b97ff3f")
)]
#[case::ten_million_leaves(
    10_000_000,
    b256!("0xf12610d51ac4634dac132d00a33d9db0701930e7acb08092be4e6600c77ea41d")
)]
#[case::fifteen_million_leaves(
    15_000_000,
    b256!("0xe5fff80c24ab2333985d8db4f3fc3e41a4e080694c68045b1f85bb3388270084")
)]
fn root_after_the_leaves_of_the_paper_equals_the_published_root(
    #[case] leaf_count: u64,
    #[case] published_root: B256,
) {
    let mut belt: MerkleMountainBelt = MerkleMountainBelt::default();
    for first in (1..=leaf_count).step_by(BATCH_SIZE) {
        let last = leaf_count.min(first + BATCH_SIZE as u64 - 1);
        let batch: Vec<B256> = (first..=last).map(leaf).collect();
        belt.append(&batch)
            .expect("the append does not go past the maximum leaf count");
    }

    assert_eq!(belt.leaf_count(), leaf_count);
    assert_eq!(belt.root(), published_root);
}
