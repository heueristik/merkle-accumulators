//! Append-only lists of leaves with a root that commits to all leaves, and membership paths that prove a leaf:
//! - `MerkleMountainBelt`, the Merkle Mountain Belt (Cevallos, Hambrock and Stewart, "The Merkle Mountain Belt",
//!   arXiv 2511.13582), in which the newest leaves have short membership paths.
//! - `GrowingDepthMerkleTree`, a Merkle tree that adds a level each time it is full.
//!
//! WARNING: With `Keccak256Hasher`, a leaf that is the keccak256 hash of 64 bytes allows a second preimage attack,
//! because it reads as an inner node and a membership path then proves each half of those bytes as a leaf, so compute
//! each leaf as the hash of data that is not 64 bytes long, or with a hash function other than keccak256.

mod belt;
mod error;
mod growing_depth_tree;
mod hasher;
mod path;

pub use belt::MerkleMountainBelt;
pub use error::Error;
pub use growing_depth_tree::GrowingDepthMerkleTree;
pub use hasher::{Keccak256Hasher, NodeHasher};
pub use path::{MembershipPath, Sibling};

/// Runs the Rust examples of the README as doctests.
#[cfg(doctest)]
#[doc = include_str!("../README.md")]
struct ReadmeExamples;
