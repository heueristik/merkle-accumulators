# Merkle accumulators

Two append-only Merkle accumulators for Solidity and Rust: the Merkle Mountain Belt and a growing-depth Merkle tree. Each has one root that commits to all leaves, and a contract stores only the nodes that later appends need.

| For $n$ leaves                                         | Merkle Mountain Belt                                  | Growing-depth Merkle tree                                            |
| :----------------------------------------------------- | :---------------------------------------------------- | :------------------------------------------------------------------- |
| Maximum leaf count                                     | $2^{64} - 2$                                          | $2^{256} - 1$ in Solidity                                            |
| Stored nodes, at most                                  | $3 \lfloor \log_2 (n + 1) \rfloor$: 3 per mountain    | $\lfloor \log_2 n \rfloor + 1$: 1 per level                          |
| Node hashes per append of one leaf                     | $O(1)$ on average, $O(\log n)$ at most, with the root | $O(1)$ on average, $O(\log n)$ at most, and $O(\log n)$ for the root |
| Nodes in the membership path of the $k$-th newest leaf | $\le 2 \log_2 k + 3$                                  | $\lfloor \log_2 n \rfloor + 1$                                       |

## Packages

- [Merkle accumulators for Solidity](contracts/README.md), in `contracts/`: the abstract contracts `MerkleMountainBelt` and `GrowingDepthMerkleTree`, as a Soldeer package.
- [Merkle accumulators for Rust](crates/merkle-accumulators/README.md), in `crates/merkle-accumulators/`: the crate `merkle-accumulators`, which gives the membership path of each leaf, with the same roots as the contracts.

`just check` runs every check that CI runs, for both packages and for the comparison of their roots.

## Merkle Mountain Belt

A Merkle Mountain Belt keeps its leaves in mountains, perfect binary trees whose height does not grow toward the newest leaves. A range node hashes the peaks of neighboring mountains, and the root hashes the range nodes, both from left to right. So the newest leaves are closest to the root and have the shortest membership paths. The belt is by Alfonso Cevallos, Robert Hambrock and Alistair Stewart ([arXiv 2511.13582](https://arxiv.org/abs/2511.13582)).

![A belt of 21 leaves in four mountains and three ranges](docs/merkle-mountain-belt.svg)

*Figure 1: A belt of 21 leaves in four mountains and three ranges, with the oldest leaf on the left.*

## Growing-depth Merkle tree

A growing-depth Merkle tree is a binary Merkle tree that adds a level each time it is full, so its depth is the bit length of the leaf count. Its root is the root of the perfect binary tree of that depth, with empty leaves after the last leaf, and a membership path holds one sibling for each level.

![A growing-depth Merkle tree of 21 leaves and depth 5](docs/growing-depth-merkle-tree.svg)

*Figure 2: A tree of 21 leaves (10101 in binary) has depth 5. The root hashes the stored left siblings of the one bits, on levels 0, 2 and 4, with empty subtree roots.*
