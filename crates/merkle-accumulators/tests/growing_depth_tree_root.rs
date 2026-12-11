//! Checks the root, the depth and the append of the growing-depth Merkle tree.

mod common;

use alloy_primitives::B256;
use merkle_accumulators::{Error, GrowingDepthMerkleTree, Keccak256Hasher, NodeHasher};
use proptest::{collection::vec, prelude::*};
use rstest::rstest;

use common::{growing_depth_tree, hash, leaf};

const EMPTY_LEAF: B256 = Keccak256Hasher::EMPTY_LEAF;

#[test]
fn root_of_the_tree_without_leaves_is_the_empty_leaf() {
    assert_eq!(growing_depth_tree(0).root(), EMPTY_LEAF);
}

#[test]
fn root_of_one_leaf_is_the_keccak256_hash_of_the_leaf_and_the_empty_leaf() {
    assert_eq!(growing_depth_tree(1).root(), hash(leaf(1), EMPTY_LEAF));
}

#[test]
fn root_of_two_leaves_adds_a_level_of_two_empty_leaves() {
    let expected = hash(hash(leaf(1), leaf(2)), hash(EMPTY_LEAF, EMPTY_LEAF));

    assert_eq!(growing_depth_tree(2).root(), expected);
}

#[test]
fn root_matches_the_reference_for_each_leaf_count_up_to_300() {
    let leaves: Vec<B256> = (1..=300).map(leaf).collect();
    let mut tree: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();

    for count in 1..=leaves.len() {
        tree.append(&leaves[count - 1..count])
            .expect("no leaf of the paper is the empty leaf");

        assert_eq!(
            tree.root(),
            reference_root(&leaves[..count]),
            "count {count}"
        );
    }
}

#[test]
fn root_and_append_use_the_empty_leaf_of_the_node_hasher() {
    assert_ne!(
        OtherEmptyLeafHasher::EMPTY_LEAF,
        EMPTY_LEAF,
        "the test hasher overrides the empty leaf"
    );
    let mut tree = GrowingDepthMerkleTree::<OtherEmptyLeafHasher>::default();

    assert_eq!(tree.root(), OtherEmptyLeafHasher::EMPTY_LEAF);
    assert_eq!(
        tree.append(&[OtherEmptyLeafHasher::EMPTY_LEAF]),
        Err(Error::EmptyLeaf { index: 0 })
    );
}

#[rstest]
#[case::without_leaves(0, 0)]
#[case::one_leaf(1, 1)]
#[case::full_at_depth_1(2, 2)]
#[case::below_a_power_of_two(7, 3)]
#[case::at_a_power_of_two(8, 4)]
fn depth_is_the_bit_length_of_the_leaf_count(#[case] count: u64, #[case] depth: u32) {
    assert_eq!(growing_depth_tree(count).depth(), depth);
}

#[test]
fn append_of_no_leaves_leaves_the_tree_unchanged() {
    let mut tree = growing_depth_tree(5);
    let before = tree.clone();
    tree.append(&[])
        .expect("an append of no leaves adds no empty leaf");

    assert_eq!(tree, before);
}

#[test]
fn append_accepts_the_zero_leaf() {
    let mut tree: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
    tree.append(&[B256::ZERO])
        .expect("the zero leaf is not the empty leaf");

    assert_eq!(tree.root(), hash(B256::ZERO, EMPTY_LEAF));
}

#[test]
fn append_errors_on_the_empty_leaf_and_leaves_the_tree_unchanged() {
    let mut tree = growing_depth_tree(3);
    let before = tree.clone();

    assert_eq!(
        tree.append(&[leaf(4), EMPTY_LEAF, leaf(6)]),
        Err(Error::EmptyLeaf { index: 4 })
    );
    assert_eq!(tree, before);
}

proptest! {
    #[test]
    fn append_gives_the_same_tree_for_each_split_of_the_leaves(
        append_sizes in vec(0..=40u64, 0..=30),
    ) {
        let mut split: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
        let mut next = 1;

        for size in append_sizes {
            let batch: Vec<B256> = (next..next + size).map(leaf).collect();
            split.append(&batch).expect("no leaf of the paper is the empty leaf");
            next += size;

            prop_assert_eq!(&split, &growing_depth_tree(next - 1), "leaf count {}", next - 1);
        }
    }
}

/// The root of the perfect binary tree over the leaves and the empty leaves after them, with the smallest width above
/// the leaf count.
fn reference_root(leaves: &[B256]) -> B256 {
    let width = (leaves.len() + 1).next_power_of_two();
    let mut nodes = leaves.to_vec();
    nodes.resize(width, EMPTY_LEAF);

    while nodes.len() > 1 {
        let (pairs, _) = nodes.as_chunks::<2>();
        nodes = pairs
            .iter()
            .map(|&[left, right]| hash(left, right))
            .collect();
    }

    nodes[0]
}

/// The node hash of `Keccak256Hasher` with another empty leaf: the default empty leaf with its first byte flipped.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct OtherEmptyLeafHasher;

impl NodeHasher for OtherEmptyLeafHasher {
    const EMPTY_LEAF: B256 = {
        let mut bytes = Keccak256Hasher::EMPTY_LEAF.0;
        bytes[0] ^= 0xff;
        B256::new(bytes)
    };

    fn hash_nodes(left: &B256, right: &B256) -> B256 {
        Keccak256Hasher::hash_nodes(left, right)
    }
}
