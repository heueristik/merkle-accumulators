# Merkle accumulators for Rust

[![Workflow status](https://img.shields.io/github/actions/workflow/status/heueristik/merkle-accumulators/crates.yml?branch=main&style=flat-square&logo=rust&logoColor=white&label=tests)](https://github.com/heueristik/merkle-accumulators/actions/workflows/crates.yml) ![Test coverage](https://img.shields.io/badge/coverage-100%25-brightgreen?style=flat-square) [![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](https://github.com/heueristik/merkle-accumulators/blob/main/LICENSE)

Two append-only Merkle accumulators as Rust types. Each has one root that commits to all leaves, and keeps every node, so that it gives the membership path of each leaf.

- `MerkleMountainBelt`: the Merkle Mountain Belt of Cevallos, Hambrock and Stewart ([arXiv 2511.13582](https://arxiv.org/abs/2511.13582)), in which the membership path of the $k$-th newest leaf has at most $2 \log_2 k + 3$ nodes.
- `GrowingDepthMerkleTree`: a binary Merkle tree that adds a level each time it is full, in which a membership path holds one sibling for each level.

The [merkle-accumulators](https://github.com/heueristik/merkle-accumulators) repository explains both accumulators, and has Solidity contracts that give the same roots with the default hasher.

## Getting started

```toml
[dependencies]
alloy-primitives = "1.7.3"
merkle-accumulators = { git = "https://github.com/heueristik/merkle-accumulators.git", tag = "v0.1.0" }
```

```rust
use alloy_primitives::{B256, keccak256};
use merkle_accumulators::{Error, GrowingDepthMerkleTree, MerkleMountainBelt};

fn main() -> Result<(), Error> {
    let leaves: Vec<B256> = (0u64..5).map(|number| keccak256(number.to_be_bytes())).collect();

    let mut belt: MerkleMountainBelt = MerkleMountainBelt::default();
    belt.append(&leaves)?;
    let path = belt.path(0)?;
    assert!(path.verify(&leaves[0], &belt.root()));

    let mut tree: GrowingDepthMerkleTree = GrowingDepthMerkleTree::default();
    tree.append(&leaves)?;
    let path = tree.path(0)?;
    assert!(path.verify(&leaves[0], &tree.root()));
    Ok(())
}
```

## How it works

### Merkle Mountain Belt

The leaves are in mountains: perfect binary trees whose roots are their peaks. A range is a group of neighboring mountains, and its range node hashes their peaks from left to right. The root hashes the range nodes from left to right, and the belt node of a range is the result of that hash up to the range before it. The heights of the mountains do not grow toward the newest leaves, so the newest leaves have the shortest membership paths.

### Growing-depth Merkle tree

The empty leaf fills each position after the last leaf, and an empty subtree root is the root of a subtree of only empty leaves.

## Hashers

Both types take a hasher `H: NodeHasher`, which is `Keccak256Hasher` by default. `H::hash_nodes` hashes two nodes into their parent, and `H::EMPTY_LEAF` is the empty leaf of the tree.

## Membership paths

The Solidity contracts do not store the leaves. To get the membership path of a leaf, append all leaves in the order of the contract, for example from its events, and call `path(index)`. If the contract keeps the default node hash and empty leaf, the path from the default `Keccak256Hasher` verifies against the root of the contract; for other hooks, implement `NodeHasher` with the same node hash and empty leaf.

> [!WARNING]
> `verify` checks only that the leaf and the siblings hash to the root, so an inner node verifies with the rest of a path. With `Keccak256Hasher`, no leaf may be the keccak256 hash of 64 bytes. Such a leaf allows a second preimage attack: it reads as an inner node, so a path proves each half of those bytes as a leaf that no one appended, and two belts with different leaves can have the same root. Compute each leaf as the hash of data that is not 64 bytes long, or with a hash function other than keccak256. A path of the tree also proves `H::EMPTY_LEAF` at each position after the last leaf, so reject it as a leaf.

## Benchmark

`just crates-benchmark` times the operations with keccak256 node hashes, writes the values to `target/criterion/` and draws the charts in `docs/`. These times are from an Apple M5 Pro.

An append of 2<sup>16</sup> leaves to an accumulator without leaves takes 140 ns per leaf for the belt and 152 ns per leaf for the tree.

### Time after 2<sup>20</sup> leaves

| Operation               | Merkle Mountain Belt | Growing-depth Merkle tree |
| :---------------------- | -------------------: | ------------------------: |
| Root                    | 2.6 µs               | 2.9 µs                    |
| Path of the newest leaf | 5.4 µs               | 2.8 µs                    |
| Path of the oldest leaf | 2.7 µs               | 2.8 µs                    |

### Time against the leaf count

![Time of the root against the leaf count](docs/benchmark-root.svg)

*Figure 1: Time of the root.*

![Time of the path of the newest leaf against the leaf count](docs/benchmark-path-of-the-newest-leaf.svg)

*Figure 2: Time of the path of the newest leaf.*

![Time of the path of the oldest leaf against the leaf count](docs/benchmark-path-of-the-oldest-leaf.svg)

*Figure 3: Time of the path of the oldest leaf.*

Both accumulators keep every node of their mountains or full subtrees, so a path reads these siblings and does not hash them again. These nodes are about twice as many as the leaves. For a path, the belt also hashes the peaks and the range nodes to the left of the leaf from left to right, so the path of the newest leaf takes the longest.
