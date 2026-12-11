use std::marker::PhantomData;

use alloy_primitives::B256;

use crate::{Error, Keccak256Hasher, MembershipPath, NodeHasher, Sibling};

/// An append-only list of leaves; it keeps all nodes of its mountains for the membership paths.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MerkleMountainBelt<H = Keccak256Hasher> {
    /// The nodes of the mountains on each level, from the leaves up; a node on level `l` at position `p` is the root of
    /// the leaves `p * 2^l` to `(p + 1) * 2^l - 1`.
    levels: Vec<Vec<B256>>,
    /// The mountains from the oldest to the newest; each covers the leaves after those of the mountains before it.
    mountains: Vec<Mountain>,
    hasher: PhantomData<H>,
}

/// A perfect binary tree over `2^height` consecutive leaves, with its root as the peak.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Mountain {
    peak: B256,
    height: u32,
}

/// The constants do not depend on the hasher; they are on the default type, so that a caller names no hasher.
impl MerkleMountainBelt {
    /// The root of the belt without leaves, and also of the belt whose only leaf is zero, because the root of a belt
    /// with one leaf is that leaf.
    pub const EMPTY_ROOT: B256 = B256::ZERO;

    /// The maximum leaf count; the leaf count plus one must fit in 64 bits.
    pub const MAX_LEAF_COUNT: u64 = u64::MAX - 1;
}

impl<H: NodeHasher> Default for MerkleMountainBelt<H> {
    fn default() -> Self {
        Self {
            levels: Vec::new(),
            mountains: Vec::new(),
            hasher: PhantomData,
        }
    }
}

impl<H: NodeHasher> MerkleMountainBelt<H> {
    /// Appends the leaves in their order, or returns `Error::LeafCountTooLarge` and does not change the belt.
    pub fn append(&mut self, leaves: &[B256]) -> Result<(), Error> {
        leaf_count_after(self.leaf_count(), leaves.len())?;

        for &leaf in leaves {
            self.add(leaf);
        }

        Ok(())
    }

    /// Returns the range nodes hashed from left to right into one node, or `MerkleMountainBelt::EMPTY_ROOT` for the belt
    /// without leaves.
    #[must_use]
    pub fn root(&self) -> B256 {
        bag::<H>(self.range_nodes()).unwrap_or(MerkleMountainBelt::EMPTY_ROOT)
    }

    /// Returns the membership path of the leaf at `index`, counted from 0 at the oldest leaf, or
    /// `Error::IndexOutOfRange`.
    pub fn path(&self, index: u64) -> Result<MembershipPath<H>, Error> {
        let out_of_range = Error::IndexOutOfRange {
            index,
            leaf_count: self.leaf_count(),
        };
        let position = usize::try_from(index).map_err(|_| out_of_range)?;

        let ranges = self.ranges();
        let (leaf_range, leaf_mountain, height) =
            locate_leaf(&ranges, position).ok_or(out_of_range)?;
        let peaks: Vec<B256> = ranges[leaf_range]
            .iter()
            .map(|mountain| mountain.peak)
            .collect();

        // The bag of the peaks before the mountain of the leaf is both the sibling of its peak and a step of the range
        // node, so the range node of that range continues the bag instead of starting it again.
        let (left_peaks, peak_siblings) = bag_path::<H>(&peaks, leaf_mountain);
        let range_nodes: Vec<B256> = ranges
            .iter()
            .enumerate()
            .filter_map(|(range_index, range)| {
                if range_index == leaf_range {
                    bag_from::<H>(left_peaks, peaks[leaf_mountain..].iter().copied())
                } else {
                    bag::<H>(range.iter().map(|mountain| mountain.peak))
                }
            })
            .collect();
        let (_, range_siblings) = bag_path::<H>(&range_nodes, leaf_range);

        let mut siblings = self.mountain_path(position, height);
        siblings.extend(peak_siblings);
        siblings.extend(range_siblings);

        Ok(MembershipPath::new(siblings))
    }

    /// Returns the number of leaves.
    #[must_use]
    pub fn leaf_count(&self) -> u64 {
        self.levels.first().map_or(0, |leaves| leaves.len() as u64)
    }

    /// Adds the leaf as a mountain of height 0, then merges the rightmost two neighbor mountains of equal height.
    fn add(&mut self, leaf: B256) {
        self.push_node(0, leaf);
        self.mountains.push(Mountain {
            peak: leaf,
            height: 0,
        });

        let pair = (1..self.mountains.len())
            .rev()
            .find(|&right| self.mountains[right - 1].height == self.mountains[right].height);

        if let Some(right) = pair {
            let left = self.mountains[right - 1];
            let merged = Mountain {
                peak: H::hash_nodes(&left.peak, &self.mountains[right].peak),
                height: left.height + 1,
            };

            // The two mountains cover the next aligned block of their level, so the peak is the next node of its level.
            self.push_node(merged.height, merged.peak);
            self.mountains[right - 1] = merged;
            self.mountains.remove(right);
        }
    }

    /// Appends the node to `level`, which is at most one above the highest level.
    fn push_node(&mut self, level: u32, node: B256) {
        let level = level as usize;

        if self.levels.len() == level {
            self.levels.push(Vec::new());
        }

        self.levels[level].push(node);
    }

    /// Returns the siblings of the leaf at `position` in its mountain of `height`, from the leaf up.
    fn mountain_path(&self, position: usize, height: u32) -> Vec<Sibling> {
        (0..height)
            .map(|level| {
                let node_position = position >> level;
                Sibling {
                    node: self.levels[level as usize][node_position ^ 1],
                    is_left: node_position % 2 == 1,
                }
            })
            .collect()
    }

    /// Returns the peaks of each range hashed from left to right into one node, from the oldest range to the newest.
    fn range_nodes(&self) -> Vec<B256> {
        self.ranges()
            .into_iter()
            .filter_map(|range| bag::<H>(range.iter().map(|mountain| mountain.peak)))
            .collect()
    }

    /// Returns the mountains of each range, from the oldest range to the newest.
    fn ranges(&self) -> Vec<&[Mountain]> {
        let mountains = &self.mountains;
        let mut ranges = Vec::new();
        let mut start = 0;

        for next in 1..mountains.len() {
            // A range ends after a mountain that is two higher than the next one or that ends a pair of equal height.
            let left = mountains[next - 1].height;
            let is_two_higher = left == mountains[next].height + 2;
            let ends_pair = next >= 2 && mountains[next - 2].height == left;

            if is_two_higher || ends_pair {
                ranges.push(&mountains[start..next]);
                start = next;
            }
        }

        if start < mountains.len() {
            ranges.push(&mountains[start..]);
        }

        ranges
    }
}

/// Returns the leaf count after an append, or an error if the append goes past the maximum leaf count.
fn leaf_count_after(leaf_count: u64, append_size: usize) -> Result<u64, Error> {
    u64::try_from(append_size)
        .ok()
        .and_then(|size| leaf_count.checked_add(size))
        .filter(|&count| count <= MerkleMountainBelt::MAX_LEAF_COUNT)
        .ok_or(Error::LeafCountTooLarge {
            leaf_count,
            append_size,
        })
}

/// Hashes the nodes from left to right into one node: `hash(hash(hash(a, b), c), d)`; no nodes give no node.
fn bag<H: NodeHasher>(nodes: impl IntoIterator<Item = B256>) -> Option<B256> {
    nodes
        .into_iter()
        .reduce(|left, right| H::hash_nodes(&left, &right))
}

/// Hashes the nodes from left to right into the node, which is a bag of the nodes before them.
fn bag_from<H: NodeHasher>(
    node: Option<B256>,
    nodes: impl IntoIterator<Item = B256>,
) -> Option<B256> {
    match node {
        Some(node) => Some(
            nodes
                .into_iter()
                .fold(node, |left, right| H::hash_nodes(&left, &right)),
        ),
        None => bag::<H>(nodes),
    }
}

/// Returns the range of the leaf at `position`, its mountain in that range, and the height of that mountain.
fn locate_leaf(ranges: &[&[Mountain]], position: usize) -> Option<(usize, usize, u32)> {
    let mut first_leaf = 0;

    for (range_index, range) in ranges.iter().enumerate() {
        for (mountain_index, mountain) in range.iter().enumerate() {
            let size = 1usize << mountain.height;

            if position < first_leaf + size {
                return Some((range_index, mountain_index, mountain.height));
            }

            first_leaf += size;
        }
    }

    None
}

/// Returns the bag of the nodes before `position`, and the siblings of the node at `position` in `bag(nodes)`, from the
/// node up.
fn bag_path<H: NodeHasher>(nodes: &[B256], position: usize) -> (Option<B256>, Vec<Sibling>) {
    let left = bag::<H>(nodes[..position].iter().copied());

    let siblings = left
        .map(|node| Sibling {
            node,
            is_left: true,
        })
        .into_iter()
        .chain(nodes[position + 1..].iter().map(|&node| Sibling {
            node,
            is_left: false,
        }))
        .collect();

    (left, siblings)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn leaf_count_after_accepts_an_append_up_to_the_maximum_leaf_count() {
        assert_eq!(
            leaf_count_after(MerkleMountainBelt::MAX_LEAF_COUNT - 1, 1),
            Ok(MerkleMountainBelt::MAX_LEAF_COUNT)
        );
    }

    #[test]
    fn leaf_count_after_errors_on_an_append_past_the_maximum_leaf_count() {
        assert_eq!(
            leaf_count_after(MerkleMountainBelt::MAX_LEAF_COUNT, 1),
            Err(Error::LeafCountTooLarge {
                leaf_count: MerkleMountainBelt::MAX_LEAF_COUNT,
                append_size: 1
            })
        );
    }

    #[test]
    fn leaf_count_after_errors_on_an_append_past_the_largest_u64() {
        assert_eq!(
            leaf_count_after(MerkleMountainBelt::MAX_LEAF_COUNT, usize::MAX),
            Err(Error::LeafCountTooLarge {
                leaf_count: MerkleMountainBelt::MAX_LEAF_COUNT,
                append_size: usize::MAX
            })
        );
    }
}
