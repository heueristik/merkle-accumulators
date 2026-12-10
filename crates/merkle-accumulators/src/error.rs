use thiserror::Error;

use crate::MerkleMountainBelt;

/// The errors of a belt.
#[derive(Clone, Copy, Debug, Error, PartialEq, Eq)]
pub enum Error {
    /// An append would make the leaf count larger than `MerkleMountainBelt::MAX_LEAF_COUNT`.
    #[error(
        "an append of {append_size} leaves to {leaf_count} leaves goes past the maximum leaf count {maximum}",
        maximum = MerkleMountainBelt::MAX_LEAF_COUNT
    )]
    LeafCountTooLarge { leaf_count: u64, append_size: usize },

    /// No leaf has the index.
    #[error("the index {index} is not below the leaf count {leaf_count}")]
    IndexOutOfRange { index: u64, leaf_count: u64 },
}
