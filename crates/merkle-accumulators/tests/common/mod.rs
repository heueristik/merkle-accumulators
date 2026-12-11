#![allow(dead_code)]

use alloy_primitives::{B256, keccak256};
use merkle_accumulators::{
    GrowingDepthMerkleTree, Keccak256Hasher, MembershipPath, MerkleMountainBelt, NodeHasher,
};

/// Returns leaf number `number` of the code of the paper, counted from 1: keccak256 of the number as 8 little-endian
/// bytes.
pub fn leaf(number: u64) -> B256 {
    keccak256(number.to_le_bytes())
}

/// Returns a belt with the leaves from number 1 to number `count`.
pub fn belt(count: u64) -> MerkleMountainBelt {
    let mut belt: MerkleMountainBelt = MerkleMountainBelt::default();
    let leaves: Vec<B256> = (1..=count).map(leaf).collect();

    belt.append(&leaves)
        .expect("the append does not go past the maximum leaf count");

    belt
}

/// Returns a growing-depth Merkle tree with the leaves from number 1 to number `count`.
pub fn growing_depth_tree(count: u64) -> GrowingDepthMerkleTree {
    let mut tree: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
    let leaves: Vec<B256> = (1..=count).map(leaf).collect();

    tree.append(&leaves)
        .expect("no leaf of the paper is the empty leaf");

    tree
}

/// Hashes two nodes into their parent with `Keccak256Hasher`.
pub fn hash(left: B256, right: B256) -> B256 {
    Keccak256Hasher::hash_nodes(&left, &right)
}

/// Asserts that the path proves the leaf against the root, and that a change of the node or the side of any sibling
/// makes `verify` fail.
pub fn assert_verify_fails_on_each_changed_sibling(
    path: &MembershipPath,
    leaf: &B256,
    root: &B256,
    context: &str,
) {
    assert!(
        path.verify(leaf, root),
        "the unchanged path of {context} verifies"
    );

    for position in 0..path.siblings.len() {
        let mut changed_node = path.clone();
        changed_node.siblings[position].node.0[0] ^= 0xff;
        let mut changed_side = path.clone();
        changed_side.siblings[position].is_left ^= true;

        assert!(
            !changed_node.verify(leaf, root),
            "{context} sibling {position} node"
        );
        assert!(
            !changed_side.verify(leaf, root),
            "{context} sibling {position} side"
        );
    }
}
