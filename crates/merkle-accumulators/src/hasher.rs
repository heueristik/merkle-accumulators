use alloy_primitives::{B256, keccak256};

/// Hashes two nodes of a belt into their parent.
pub trait NodeHasher {
    fn hash_nodes(left: &B256, right: &B256) -> B256;
}

/// The keccak256 hash of the 64 bytes of both nodes, with no tag, as in the code of the paper and in BEEFY.
///
/// A leaf must not be the keccak256 hash of 64 bytes, or a path can prove an inner node as a leaf.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Keccak256Hasher;

impl NodeHasher for Keccak256Hasher {
    fn hash_nodes(left: &B256, right: &B256) -> B256 {
        let mut both = [0u8; 64];
        both[..32].copy_from_slice(left.as_slice());
        both[32..].copy_from_slice(right.as_slice());
        keccak256(both)
    }
}
