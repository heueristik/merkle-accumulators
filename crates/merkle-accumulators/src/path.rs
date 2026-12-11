use std::marker::PhantomData;

use alloy_primitives::B256;

use crate::{Keccak256Hasher, NodeHasher};

/// The siblings of the nodes from a leaf up to the root, which prove that the leaf is in a belt or a tree.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MembershipPath<H = Keccak256Hasher> {
    /// The siblings from the leaf up; the path of the only leaf of a belt is empty.
    pub siblings: Vec<Sibling>,
    hasher: PhantomData<H>,
}

/// A node next to the path, and whether it is the left child of their parent.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Sibling {
    /// The node next to the path.
    pub node: B256,
    /// Whether the node is the left child, so that the path node is the right child.
    pub is_left: bool,
}

impl<H: NodeHasher> MembershipPath<H> {
    /// Returns the path with the siblings from the leaf up.
    #[must_use]
    pub fn new(siblings: Vec<Sibling>) -> Self {
        Self {
            siblings,
            hasher: PhantomData,
        }
    }

    /// Returns true if the root that the leaf and the siblings give is `root`; an inner node in place of the leaf gives
    /// `root` too, with the rest of a path.
    #[must_use]
    pub fn verify(&self, leaf: &B256, root: &B256) -> bool {
        let computed_root = self.siblings.iter().fold(*leaf, |node, sibling| {
            if sibling.is_left {
                H::hash_nodes(&sibling.node, &node)
            } else {
                H::hash_nodes(&node, &sibling.node)
            }
        });

        computed_root == *root
    }
}
