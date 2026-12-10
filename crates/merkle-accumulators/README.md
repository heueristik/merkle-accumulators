# merkle-accumulators

Two append-only Merkle accumulators that give the membership path of each leaf:

- `MerkleMountainBelt`: the Merkle Mountain Belt of Cevallos, Hambrock and Stewart ([arXiv 2511.13582](https://arxiv.org/abs/2511.13582)), in which the membership path of the $k$-th newest leaf has at most $2 \log_2 k + 3$ nodes.
- `GrowingDepthMerkleTree`: a binary Merkle tree that adds a level each time it is full, in which a membership path holds one sibling for each level.

With the default hasher, both give the same roots as the Solidity contracts of [merkle-accumulators](https://github.com/heueristik/merkle-accumulators).

## Getting Started

```toml
[dependencies]
merkle-accumulators = { git = "https://github.com/heueristik/merkle-accumulators.git", tag = "v0.1.0" }
```

```rust
use merkle_accumulators::{GrowingDepthMerkleTree, MerkleMountainBelt};

let mut belt: MerkleMountainBelt = MerkleMountainBelt::default();
belt.append(&leaves)?;
let path = belt.path(0)?;
assert!(path.verify(&leaves[0], &belt.root()));

let mut tree: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
tree.append(&leaves)?;
let path = tree.path(0)?;
assert!(path.verify(&leaves[0], &tree.root()));
```

Both types keep all leaves, so that they can give the membership path of each leaf. They take a hasher `H: NodeHasher`, which is `Keccak256Hasher` by default, and `H::EMPTY_LEAF` is the empty leaf of the tree.

## Membership paths

The Solidity contracts do not store the leaves. To get the membership path of a leaf, append all leaves in the order of the contract, for example from its events, and call `path(index)`. If the contract keeps the default node hash and empty leaf, the path from the default `Keccak256Hasher` verifies against the root of the contract; for other hooks, implement `NodeHasher` with the same node hash and empty leaf.

## Benchmark

`just crates-benchmark` times the operations with keccak256 nodes, writes the values to `target/criterion/` and draws the charts in `docs/`. These times are from an Apple M5 Pro.

An append of 2<sup>16</sup> leaves to the empty accumulator takes 135 ns per leaf for the belt and 136 ns per leaf for the tree.

### Time after 2<sup>20</sup> leaves

| Operation               | Merkle Mountain Belt | Growing-depth Merkle tree |
| :---------------------- | -------------------: | ------------------------: |
| Root                    | 2.5 µs               | 2.8 µs                    |
| Path of the newest leaf | 5.0 µs               | 2.7 µs                    |
| Path of the oldest leaf | 2.7 µs               | 2.7 µs                    |

### Time against the leaf count

**Root**:

![Time of the root against the leaf count](docs/benchmark-root.svg)

**Path of the newest leaf**:

![Time of the path of the newest leaf against the leaf count](docs/benchmark-path-of-the-newest-leaf.svg)

**Path of the oldest leaf**:

![Time of the path of the oldest leaf against the leaf count](docs/benchmark-path-of-the-oldest-leaf.svg)

Both accumulators keep every node of their mountains or full subtrees, which takes about twice the memory of their leaves, so a path reads these siblings. For a path, the belt also bags the peaks and the range nodes to the left of the leaf, so the path of the newest leaf takes the longest.
