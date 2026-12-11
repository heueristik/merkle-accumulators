use std::marker::PhantomData;

use alloy_primitives::B256;

use crate::{Error, Keccak256Hasher, MembershipPath, NodeHasher, Sibling};

/// An append-only list of leaves in a Merkle tree that adds leaves from left to right and adds a level each time it is
/// full, so that its depth is the bit length of the leaf count; it keeps all leaves for the membership paths.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GrowingDepthMerkleTree<H = Keccak256Hasher> {
    /// The nodes of each level whose subtrees hold only leaves, from the leaves up.
    levels: Vec<Vec<B256>>,
    hasher: PhantomData<H>,
}

impl<H: NodeHasher> Default for GrowingDepthMerkleTree<H> {
    fn default() -> Self {
        Self {
            levels: Vec::new(),
            hasher: PhantomData,
        }
    }
}

impl<H: NodeHasher> GrowingDepthMerkleTree<H> {
    /// Appends the leaves in their order, or returns `Error::EmptyLeaf` for the first leaf that is `H::EMPTY_LEAF` and
    /// does not change the tree.
    pub fn append(&mut self, leaves: &[B256]) -> Result<(), Error> {
        if let Some(position) = leaves.iter().position(|leaf| *leaf == H::EMPTY_LEAF) {
            return Err(Error::EmptyLeaf {
                index: self.leaf_count() + position as u64,
            });
        }

        for &leaf in leaves {
            self.add(leaf);
        }

        Ok(())
    }

    /// Returns the root of the perfect binary tree of `depth()` levels over the leaves and the empty leaves after them.
    #[must_use]
    pub fn root(&self) -> B256 {
        self.node(self.depth(), 0)
    }

    /// Returns the membership path of the leaf at `index`, counted from 0 at the oldest leaf, or
    /// `Error::IndexOutOfRange`.
    pub fn path(&self, index: u64) -> Result<MembershipPath<H>, Error> {
        if index >= self.leaf_count() {
            return Err(Error::IndexOutOfRange {
                index,
                leaf_count: self.leaf_count(),
            });
        }

        let siblings = (0..self.depth())
            .map(|level| {
                let position = index >> level;
                Sibling {
                    node: self.node(level, position ^ 1),
                    is_left: position % 2 == 1,
                }
            })
            .collect();

        Ok(MembershipPath::new(siblings))
    }

    /// Returns the number of leaves.
    #[must_use]
    pub fn leaf_count(&self) -> u64 {
        self.levels.first().map_or(0, Vec::len) as u64
    }

    /// Returns the number of levels below the root: the bit length of the leaf count.
    #[must_use]
    pub fn depth(&self) -> u32 {
        u64::BITS - self.leaf_count().leading_zeros()
    }

    /// Adds the leaf, and the root of each subtree that the leaf completes.
    fn add(&mut self, leaf: B256) {
        let mut node = leaf;
        let mut level = 0;

        loop {
            if self.levels.len() == level {
                self.levels.push(Vec::new());
            }

            let nodes = &mut self.levels[level];
            nodes.push(node);

            if nodes.len() % 2 == 1 {
                return;
            }

            node = H::hash_nodes(&nodes[nodes.len() - 2], &nodes[nodes.len() - 1]);
            level += 1;
        }
    }

    /// Returns the node at `position` on `level`, where the positions after the last leaf hold empty leaves.
    fn node(&self, level: u32, position: u64) -> B256 {
        let stored = self
            .levels
            .get(level as usize)
            .zip(usize::try_from(position).ok())
            .and_then(|(nodes, position)| nodes.get(position));

        if let Some(node) = stored {
            return *node;
        }

        if u128::from(position) << level >= u128::from(self.leaf_count()) {
            return empty_subtree_root::<H>(level);
        }

        // The subtree holds the last leaf and empty leaves, so no level stores its root; level 0 stores all leaves.
        H::hash_nodes(
            &self.node(level - 1, 2 * position),
            &self.node(level - 1, 2 * position + 1),
        )
    }
}

/// Returns the root of the perfect binary tree of `level` levels over empty leaves.
fn empty_subtree_root<H: NodeHasher>(level: u32) -> B256 {
    (0..level).fold(H::EMPTY_LEAF, |node, _| H::hash_nodes(&node, &node))
}
