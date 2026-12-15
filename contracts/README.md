# Merkle accumulators for Solidity

[![Workflow status](https://img.shields.io/github/actions/workflow/status/heueristik/merkle-accumulators/contracts.yml?branch=main&style=flat-square&logo=solidity&logoColor=white&label=tests)](https://github.com/heueristik/merkle-accumulators/actions/workflows/contracts.yml) ![Test coverage](https://img.shields.io/badge/coverage-100%25-brightgreen?style=flat-square) [![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](https://github.com/heueristik/merkle-accumulators/blob/main/LICENSE)

Two append-only Merkle accumulators as abstract Solidity contracts. Each has one root that commits to all leaves, and stores only the nodes that later appends need, not the leaves.

- `MerkleMountainBelt`: the Merkle Mountain Belt of Cevallos, Hambrock and Stewart ([arXiv 2511.13582](https://arxiv.org/abs/2511.13582)), in which the membership path of the $k$-th newest leaf has at most $2 \log_2 k + 3$ nodes.
- `GrowingDepthMerkleTree`: a binary Merkle tree that adds a level each time it is full, in which a membership path holds one sibling for each level.

The [merkle-accumulators](https://github.com/heueristik/merkle-accumulators) repository explains both accumulators, and has a Rust crate with the same roots that gives the membership paths.

## Getting started

Add the package and Solady 0.1.26 to `foundry.toml`; `forge soldeer install` writes the remappings.

```toml
[dependencies]
"merkle-accumulators" = "0.1.0"
"solady" = "0.1.26"
```

Inherit the contract of the accumulator. One contract can hold several belts or trees.

```solidity
import {MerkleMountainBelt} from "merkle-accumulators-0.1.0/src/MerkleMountainBelt.sol";

contract CommitmentAccumulator is MerkleMountainBelt {
    Belt internal _belt;

    event CommitmentsAdded(bytes32[] commitments);

    function add(bytes32[] memory commitments) external returns (bytes32 root) {
        root = _append(_belt, commitments);
        emit CommitmentsAdded(commitments);
    }
}
```

```solidity
import {GrowingDepthMerkleTree} from "merkle-accumulators-0.1.0/src/GrowingDepthMerkleTree.sol";

contract CommitmentAccumulator is GrowingDepthMerkleTree {
    Tree internal _tree;

    event CommitmentsAdded(bytes32[] commitments);

    function add(bytes32[] memory commitments) external {
        _append(_tree, commitments);
        emit CommitmentsAdded(commitments);
    }

    function root() external view returns (bytes32 treeRoot) {
        treeRoot = _root(_tree);
    }
}
```

The `_append` of the belt returns the new root, because the append computes it anyway. The `_append` of the tree does not, because its root hashes once on each level, so a contract calls `_root` only when it needs the root.

The tree without leaves has the empty leaf as its root. An append of the empty leaf reverts with `EmptyLeaf`, because the tree could then have the same root as a tree with fewer leaves. A membership path proves the empty leaf at each position after the last leaf, so a verifier must reject the empty leaf.

The belt without leaves has the root zero. The root of a belt with one leaf is that leaf, so the belt whose only leaf is zero has the same root; override `_checkLeaf` to reject a leaf that is zero if a contract must tell the two belts apart.

> [!WARNING]
> With the default `_hashNodes`, no leaf may be the keccak256 hash of 64 bytes. Such a leaf allows a second preimage attack: it reads as an inner node, so a membership path proves each half of those bytes as a leaf that no one appended, and two belts with different leaves can have the same root. The contracts cannot check this rule. Compute each leaf as the hash of data that is not 64 bytes long, or with a hash function other than keccak256. The examples above append the values of their caller unchanged, so they are safe only with a trusted caller.

## How it works

### Merkle Mountain Belt

The leaves are in mountains: perfect binary trees whose roots are their peaks. A range is a group of neighboring mountains, and its range node hashes their peaks from left to right. The root hashes the range nodes from left to right, and the belt node of a range is the result of that hash up to the range before it. The heights of the mountains do not grow toward the newest leaves, so the newest leaves have the shortest membership paths.

### Growing-depth Merkle tree

The empty leaf fills each position after the last leaf, and an empty subtree root is the root of a subtree of only empty leaves. The tree stores a left sibling on each level whose bit in the leaf count is one.

## Hooks

Both contracts have hooks to override, and their NatSpec states the rules:

- `_hashNodes`, in both: hashes two nodes into their parent. The default is keccak256 of the 64 bytes of both nodes, so no leaf may be the keccak256 hash of 64 bytes.
- `_checkLeaf`, in both: reverts on a leaf that must not be added. The default accepts every leaf.
- `_typicalAppendSize`, in the belt: the append size for which the belt stores its range and belt nodes. The root does not depend on it. The default is 1.
- `_emptyLeaf`, in the tree: the leaf at each position after the last leaf. The default is keccak256 of `merkle-accumulators.empty-leaf`.
- `_emptySubtreeRootTable`, in the tree: precomputed empty subtree roots, none by default. For an expensive node hash, such as Poseidon2, `EmptySubtreeRootTable` in `merkle-accumulators-0.1.0/src/libs/EmptySubtreeRootTable.sol` computes them and writes the override: `EmptySubtreeRootTable.source(EmptySubtreeRootTable.compute(_hashNodes, _emptyLeaf(), 64))` returns the source to copy into the contract.

## Membership paths

The contracts store only the nodes that later appends need, not the leaves, and emit no events. So a contract that inherits them must publish its leaves in order, as the `CommitmentsAdded` events above do. A client appends these leaves to a `MerkleMountainBelt` or `GrowingDepthMerkleTree` of the [merkle-accumulators](https://github.com/heueristik/merkle-accumulators) Rust crate, which gives the membership path of each leaf. Its default hasher matches the default `_hashNodes` and `_emptyLeaf`, so the `verify` function of the crate accepts the path against the root of the contract. The contracts do not verify paths.

## Benchmark

The benchmark compares both accumulators with the fixed-depth `MerkleTree` of OpenZeppelin Contracts 5.7.0 at depths 8, 16, 24 and 32, with keccak256 and with Poseidon2 node hashes. The belt runs with a typical append size of 1 and of 4. With Poseidon2, the growing-depth tree reads its empty subtree roots from a table in its code.

With keccak256, storage writes take most of the gas, and the belt and the growing-depth tree use about the same gas.

With Poseidon2, the gas of the belt stays almost the same as the leaf count grows. The growing-depth tree hashes more nodes with each new level, and the fixed-depth tree hashes every level of its depth for each leaf.

The charts show each append with the root after it. Without the root, an append of 1 leaf to the growing-depth tree after 2<sup>20</sup> leaves uses 12,780 gas with keccak256 and 48,782 gas with Poseidon2.

### Gas per appended leaf after 2<sup>20</sup> leaves

Mean of 1,024 appends, each with the root after it and with cold storage. The gas of one Poseidon2 node hash is the difference between the two hash variants of the fixed-depth trees, whose node-hash count is their depth; depths 24 and 32 agree on it to within 1 gas.

![Gas per appended leaf with keccak256 after 2^20 leaves](docs/benchmark-keccak256.svg)

*Figure 1: keccak256, 78 gas per node hash.*

![Gas per appended leaf with Poseidon2 after 2^20 leaves](docs/benchmark-poseidon2.svg)

*Figure 2: Poseidon2, 35,557 gas per node hash above keccak256.*

### Gas of an append of 1 leaf against the leaf count

Mean of the appends in each of 8 intervals per doubling of the leaf count, at most the first 1,024 appends of each interval, each with the root after it and with cold storage. The charts show the fixed-depth trees of depths 8, 16 and 24, and the line of each ends at its last interval below its capacity.

![Gas of an append of 1 leaf with keccak256 against the leaf count](docs/benchmark-keccak256-leaf-count.svg)

*Figure 3: keccak256, 78 gas per node hash.*

![Gas of an append of 1 leaf with Poseidon2 against the leaf count](docs/benchmark-poseidon2-leaf-count.svg)

*Figure 4: Poseidon2, 35,557 gas per node hash above keccak256.*
