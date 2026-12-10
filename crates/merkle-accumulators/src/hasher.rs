use alloy_primitives::{B256, b256, keccak256};

/// Hashes two nodes of a belt or a tree into their parent, and gives the empty leaf of a growing-depth Merkle tree.
pub trait NodeHasher {
    /// The leaf at each position after the last leaf of a growing-depth Merkle tree, which an append rejects and which is
    /// the root of the tree without leaves: by default keccak256 of `merkle-accumulators.empty-leaf`, as in the contract,
    /// and in an override a valid input of `hash_nodes` that no application uses as a leaf, so no default value such as
    /// zero; a membership path proves it at each position after the last leaf, so a verifier must reject it.
    const EMPTY_LEAF: B256 =
        b256!("0x82063550ebca97637206eb90ad91df25186e296ae36b21fa6c8cd4bbaff92178");

    /// Returns the parent of the left and the right node; an implementation must be collision resistant, and if it
    /// reduces its inputs modulo a prime, each leaf and `EMPTY_LEAF` must be below the prime.
    fn hash_nodes(left: &B256, right: &B256) -> B256;
}

/// Hashes the 64 bytes of both nodes with keccak256, as the code of the paper does; a leaf must not be the keccak256
/// hash of 64 bytes, or it reads as an inner node and a path proves each half of those bytes as a leaf.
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn empty_leaf_is_the_keccak256_hash_of_the_tag_by_default() {
        assert_eq!(
            Keccak256Hasher::EMPTY_LEAF,
            keccak256(b"merkle-accumulators.empty-leaf")
        );
    }
}
