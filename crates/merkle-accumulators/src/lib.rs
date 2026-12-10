//! Append-only lists of leaves with a root that commits to all leaves, and membership paths that prove a leaf:
//! - `MerkleMountainBelt`, the Merkle Mountain Belt (Cevallos, Hambrock and Stewart, "The Merkle Mountain Belt",
//!   arXiv 2511.13582), in which the membership path of a recent leaf is short.

mod belt;
mod error;
mod hasher;
mod path;

pub use belt::MerkleMountainBelt;
pub use error::Error;
pub use hasher::{Keccak256Hasher, NodeHasher};
pub use path::{MembershipPath, Sibling};
