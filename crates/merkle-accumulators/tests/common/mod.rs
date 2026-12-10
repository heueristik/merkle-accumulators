#![allow(dead_code)]

use alloy_primitives::{B256, keccak256};
use merkle_accumulators::{GrowingDepthMerkleTree, MerkleMountainBelt};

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
        .expect("the leaf count is below the maximum");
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
