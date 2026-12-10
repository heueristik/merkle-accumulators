mod common;

use alloy_primitives::B256;
use merkle_accumulators::{Error, GrowingDepthMerkleTree, Keccak256Hasher, NodeHasher};
use proptest::{collection::vec, prelude::*};
use rstest::rstest;

use common::{growing_depth_tree, leaf};

const EMPTY_LEAF: B256 = Keccak256Hasher::EMPTY_LEAF;

fn hash(left: &B256, right: &B256) -> B256 {
    Keccak256Hasher::hash_nodes(left, right)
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
            .map(|[left, right]| hash(left, right))
            .collect();
    }
    nodes[0]
}

#[test]
fn root_of_the_empty_tree_is_the_empty_leaf() {
    assert_eq!(growing_depth_tree(0).root(), EMPTY_LEAF);
}

#[test]
fn root_of_one_leaf_is_the_keccak256_hash_of_the_leaf_and_the_empty_leaf() {
    assert_eq!(growing_depth_tree(1).root(), hash(&leaf(1), &EMPTY_LEAF));
}

#[test]
fn root_of_two_leaves_adds_a_level_of_two_empty_leaves() {
    let expected = hash(&hash(&leaf(1), &leaf(2)), &hash(&EMPTY_LEAF, &EMPTY_LEAF));
    assert_eq!(growing_depth_tree(2).root(), expected);
}

#[test]
fn append_accepts_the_zero_leaf() {
    let mut tree: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
    tree.append(&[B256::ZERO])
        .expect("the zero leaf is not the empty leaf");
    assert_eq!(tree.root(), hash(&B256::ZERO, &EMPTY_LEAF));
}

#[rstest]
#[case::empty(0, 0)]
#[case::one_leaf(1, 1)]
#[case::full_at_depth_1(2, 2)]
#[case::below_a_power_of_two(7, 3)]
#[case::at_a_power_of_two(8, 4)]
fn depth_is_the_bit_length_of_the_leaf_count(#[case] count: u64, #[case] depth: u32) {
    assert_eq!(growing_depth_tree(count).depth(), depth);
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
fn append_errors_on_the_empty_leaf_and_leaves_the_tree_unchanged() {
    let mut tree = growing_depth_tree(3);
    let before = tree.clone();

    assert_eq!(
        tree.append(&[leaf(4), EMPTY_LEAF, leaf(6)]),
        Err(Error::EmptyLeaf { index: 4 })
    );
    assert_eq!(tree, before);
}

#[test]
fn path_of_each_leaf_verifies_against_the_root_for_each_leaf_count_up_to_300() {
    for count in 1..=300 {
        let tree = growing_depth_tree(count);
        let root = tree.root();
        for index in 0..count {
            let path = tree.path(index).expect("the index is below the leaf count");

            assert_eq!(path.siblings.len(), tree.depth() as usize);
            assert!(
                path.verify(&leaf(index + 1), &root),
                "count {count} index {index}"
            );
        }
    }
}

#[test]
fn path_errors_on_an_index_outside_the_tree() {
    assert_eq!(
        growing_depth_tree(5).path(5),
        Err(Error::IndexOutOfRange {
            index: 5,
            leaf_count: 5
        })
    );
}

proptest! {
    #[test]
    fn root_does_not_depend_on_the_split_of_the_leaves_into_appends(
        append_sizes in vec(0..=40u64, 0..=30),
    ) {
        let mut split: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
        let mut next = 1;
        for size in append_sizes {
            let batch: Vec<B256> = (next..next + size).map(leaf).collect();
            split.append(&batch).expect("no leaf of the paper is the empty leaf");
            next += size;

            prop_assert_eq!(split.root(), growing_depth_tree(next - 1).root(), "leaf count {}", next - 1);
        }
    }
}
