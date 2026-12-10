mod common;

use alloy_primitives::{B256, keccak256};
use merkle_accumulators::{Keccak256Hasher, MerkleMountainBelt, NodeHasher};
use proptest::collection::vec;
use proptest::prelude::*;

use common::{belt, leaf};

/// The keccak256 hash of a one-byte tag and both nodes.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct TaggedHasher;

impl NodeHasher for TaggedHasher {
    fn hash_nodes(left: &B256, right: &B256) -> B256 {
        keccak256([&[1u8][..], left.as_slice(), right.as_slice()].concat())
    }
}

fn hash(left: B256, right: B256) -> B256 {
    Keccak256Hasher::hash_nodes(&left, &right)
}

#[test]
fn root_of_the_empty_belt_is_zero() {
    assert_eq!(belt(0).root(), B256::ZERO);
}

#[test]
fn root_of_one_leaf_is_the_leaf() {
    assert_eq!(belt(1).root(), leaf(1));
}

#[test]
fn root_of_two_leaves_is_the_keccak256_hash_of_both_leaves() {
    let both = [leaf(1).as_slice(), leaf(2).as_slice()].concat();

    assert_eq!(belt(2).root(), keccak256(both));
}

#[test]
fn root_of_seven_leaves_bags_one_range() {
    // Three mountains of heights 2, 1 and 0: each is one lower than the one before it, and no two form a pair.
    let first = hash(hash(leaf(1), leaf(2)), hash(leaf(3), leaf(4)));
    let expected = hash(hash(first, hash(leaf(5), leaf(6))), leaf(7));

    assert_eq!(belt(7).root(), expected);
}

#[test]
fn root_of_ten_leaves_starts_a_range_after_a_pair() {
    // Three mountains of heights 2, 2 and 1: the third starts a range, because the second is the right one of a pair.
    let first = hash(hash(leaf(1), leaf(2)), hash(leaf(3), leaf(4)));
    let second = hash(hash(leaf(5), leaf(6)), hash(leaf(7), leaf(8)));
    let expected = hash(hash(first, second), hash(leaf(9), leaf(10)));

    assert_eq!(belt(10).root(), expected);
}

#[test]
fn root_of_eleven_leaves_starts_a_range_after_a_mountain_two_higher() {
    // Three mountains of heights 3, 1 and 0: the second starts a range, because the first is two higher.
    let left = hash(hash(leaf(1), leaf(2)), hash(leaf(3), leaf(4)));
    let right = hash(hash(leaf(5), leaf(6)), hash(leaf(7), leaf(8)));
    let expected = hash(hash(left, right), hash(hash(leaf(9), leaf(10)), leaf(11)));

    assert_eq!(belt(11).root(), expected);
}

#[test]
fn root_uses_the_node_hasher_of_the_belt() {
    let mut belt = MerkleMountainBelt::<TaggedHasher>::default();
    belt.append(&[leaf(1), leaf(2)])
        .expect("the leaf count is below the maximum");

    assert_eq!(belt.root(), TaggedHasher::hash_nodes(&leaf(1), &leaf(2)));
}

#[test]
fn append_of_no_leaves_leaves_the_belt_unchanged() {
    let mut belt = belt(5);
    let before = belt.clone();
    belt.append(&[])
        .expect("the leaf count is below the maximum");

    assert_eq!(belt, before);
}

proptest! {
    #[test]
    fn root_does_not_depend_on_the_split_of_the_leaves_into_appends(
        append_sizes in vec(0..=40u64, 0..=30),
    ) {
        let mut split: MerkleMountainBelt = MerkleMountainBelt::default();
        let mut one_by_one: MerkleMountainBelt = MerkleMountainBelt::default();
        let mut next = 1;
        for size in append_sizes {
            let batch: Vec<B256> = (next..next + size).map(leaf).collect();
            split.append(&batch).expect("the leaf count is below the maximum");
            for leaf in &batch {
                one_by_one.append(&[*leaf]).expect("the leaf count is below the maximum");
            }
            next += size;

            prop_assert_eq!(split.root(), one_by_one.root(), "leaf count {}", next - 1);
        }
    }
}
