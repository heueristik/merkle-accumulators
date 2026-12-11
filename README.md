# Merkle accumulators

[![Contracts workflow status](https://img.shields.io/github/actions/workflow/status/heueristik/merkle-accumulators/contracts.yml?branch=main&style=flat-square&logo=solidity&logoColor=white&label=contracts)](https://github.com/heueristik/merkle-accumulators/actions/workflows/contracts.yml) [![Crates workflow status](https://img.shields.io/github/actions/workflow/status/heueristik/merkle-accumulators/crates.yml?branch=main&style=flat-square&logo=rust&logoColor=white&label=crates)](https://github.com/heueristik/merkle-accumulators/actions/workflows/crates.yml) ![Test coverage](https://img.shields.io/badge/coverage-100%25-brightgreen?style=flat-square) [![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)

Append-only Merkle accumulators for Solidity and Rust, each with one root that commits to all leaves.

- The **Merkle Mountain Belt** computes its root in each append with few node hashes, and gives the newest leaves the shortest membership paths.
- The **growing-depth Merkle tree** has the cheapest append when a contract reads the root only sometimes.

![A Merkle Mountain Belt of 21 leaves in four mountains and three ranges](docs/merkle-mountain-belt.svg)

*Figure 1: A Merkle Mountain Belt of 21 leaves in four mountains and three ranges, with the oldest leaf on the left.*

## Gas costs

Gas of an append of 1 leaf after 2<sup>20</sup> leaves, with the root after it: the mean of 1,024 appends, each with cold storage, from `contracts/snapshots/AppendGasBenchmark.json`. With Poseidon2, the growing-depth tree reads its empty subtree roots from a table in its code.

| Accumulator                                 |                   keccak256 |                Poseidon2 |
| :------------------------------------------ | --------------------------: | -----------------------: |
| Merkle Mountain Belt                        |                      31,497 |              **174,480** |
| Growing-depth Merkle tree                   | **29,221**[^tree-keccak256] | 783,747[^tree-poseidon2] |
| [OZ `MerkleTree`][oz-merkle-tree], depth 32 |                     212,816 |                1,350,614 |

[^tree-keccak256]: 12,780 gas for `_append` and 16,441 gas for `_root`.

[^tree-poseidon2]: 48,782 gas for `_append` and 734,965 gas for `_root`.

[oz-merkle-tree]: https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v5.7.0/contracts/utils/structs/MerkleTree.sol

![Gas of an append of 1 leaf with Poseidon2 against the leaf count](contracts/docs/benchmark-poseidon2-leaf-count.svg)

*Figure 2: Poseidon2, gas of an append of 1 leaf with the root after it, against the leaf count. The fixed-depth Merkle trees are the OZ `MerkleTree`.*

The [benchmark](contracts/README.md#benchmark) of the contracts has the charts for all leaf counts and append sizes.

## Which accumulator to use

- Use the Merkle Mountain Belt when a contract needs the root after each append and the node hash is expensive, such as Poseidon2.
- Use the Merkle Mountain Belt when clients often prove recent leaves. The membership path of the newest leaf has at most 3 nodes at every leaf count, while a path in a Merkle tree holds one node for each level.
- Use the growing-depth Merkle tree when a contract reads the root only sometimes. Its append without the root uses the least gas, and `_root` computes the root when the contract needs it.
- With keccak256 and the root after each append, the belt and the growing-depth tree use about the same gas.

## Packages

- [Merkle accumulators for Solidity](contracts/README.md), in `contracts/`: the abstract contracts `MerkleMountainBelt` and `GrowingDepthMerkleTree`, as a Soldeer package.
- [Merkle accumulators for Rust](crates/merkle-accumulators/README.md), in `crates/merkle-accumulators/`: the crate `merkle-accumulators`, which gives the membership path of each leaf, with the same roots as the contracts.

`just check` runs every check that CI runs, for both packages and for the comparison of their roots.

The node hash is keccak256 by default, and you can change it, for example to Poseidon2 for membership proofs in a zero-knowledge circuit. The contracts have [hooks](contracts/README.md#hooks) to override: the node hash, a check of each leaf, the empty leaf of the tree, and two settings that lower the gas, the typical append size of the belt and a table of empty subtree roots for the tree. In Rust, a `NodeHasher` sets the node hash and the empty leaf.

## How it works

### Merkle Mountain Belt

A Merkle Mountain Belt keeps its leaves in mountains, perfect binary trees whose height does not grow toward the newest leaves. A range node hashes the peaks of neighboring mountains, and the root hashes the range nodes, both from left to right. So the newest leaves are closest to the root and have the shortest membership paths. The belt is by Alfonso Cevallos, Robert Hambrock and Alistair Stewart ([arXiv 2511.13582](https://arxiv.org/abs/2511.13582)). Figure 1, at the top, shows a belt of 21 leaves.

### Growing-depth Merkle tree

A growing-depth Merkle tree is a binary Merkle tree that adds a level each time it is full, so its depth is the bit length of the leaf count. Its root is the root of the perfect binary tree of that depth, with empty leaves after the last leaf, and a membership path holds one sibling for each level.

![A growing-depth Merkle tree of 21 leaves and depth 5](docs/growing-depth-merkle-tree.svg)

*Figure 3: A tree of 21 leaves (10101 in binary) has depth 5. The root hashes the stored left siblings of the one bits, on levels 0, 2 and 4, with empty subtree roots.*

## Growth with the leaf count

| For $n$ leaves                                         | Merkle Mountain Belt                               | Growing-depth Merkle tree                        |
| :----------------------------------------------------- | :------------------------------------------------- | :----------------------------------------------- |
| Maximum leaf count                                     | $2^{64} - 2$                                       | $2^{256} - 1$ in Solidity                        |
| Stored nodes, at most                                  | $3 \lfloor \log_2 (n + 1) \rfloor$: 3 per mountain | $\lfloor \log_2 n \rfloor + 1$: 1 per level      |
| Node hashes per append of one leaf                     | $O(1)$ on average[^average], $O(\log n)$ at most   | $O(1)$ on average[^average], $O(\log n)$ at most |
| Node hashes of the root                                | $0$ extra: included in `_append`                   | $O(\log n)$ in `_root`                           |
| Nodes in the membership path of the $k$-th newest leaf | $\le 2 \log_2 k + 3$                               | $\lfloor \log_2 n \rfloor + 1$                   |

[^average]: The average is over consecutive appends. One append can take up to the maximum.
