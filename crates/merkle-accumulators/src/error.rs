use thiserror::Error;

use crate::MerkleMountainBelt;

/// The errors of a belt and of a growing-depth Merkle tree.
#[derive(Clone, Copy, Debug, Error, PartialEq, Eq)]
pub enum Error {
    /// An append to a belt goes past the maximum leaf count `MerkleMountainBelt::MAX_LEAF_COUNT`.
    #[error(
        "an append of {append_size} leaves to {leaf_count} leaves goes past the maximum leaf count {maximum}",
        maximum = MerkleMountainBelt::MAX_LEAF_COUNT
    )]
    LeafCountTooLarge { leaf_count: u64, append_size: usize },

    /// An append to a growing-depth Merkle tree adds the empty leaf, which could give the same root as the tree without
    /// that leaf.
    #[error("the leaf at index {index} is the empty leaf")]
    EmptyLeaf { index: u64 },

    /// No leaf has the index.
    #[error("the index {index} is not below the leaf count {leaf_count}")]
    IndexOutOfRange { index: u64, leaf_count: u64 },
}
