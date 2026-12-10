# Merkle accumulators for Solidity

Two append-only Merkle accumulators as abstract Solidity contracts. Each has one root that commits to all leaves and stores only the nodes that later appends need, not the leaves.

- `MerkleMountainBelt`: the Merkle Mountain Belt of Cevallos, Hambrock and Stewart ([arXiv 2511.13582](https://arxiv.org/abs/2511.13582)), in which the membership path of the $k$-th newest leaf has at most $2 \log_2 k + 3$ nodes.
- `GrowingDepthMerkleTree`: a binary Merkle tree that adds a level each time it is full, in which a membership path holds one sibling for each level.

[merkle-accumulators](https://github.com/heueristik/merkle-accumulators) explains both and has a Rust crate that gives the membership paths.

## Getting Started

Add the package and Solady 0.1.26 to `foundry.toml`; `forge soldeer install` writes the remappings.

```toml
[dependencies]
"merkle-accumulators" = { version = "0.1.0", git = "https://github.com/heueristik/merkle-accumulators.git", tag = "v0.1.0" }
"solady" = "0.1.26"
```

Inherit the contract of the accumulator. One contract can hold several belts or trees.

```solidity
import {MerkleMountainBelt} from "merkle-accumulators-0.1.0/contracts/src/MerkleMountainBelt.sol";

contract Registry is MerkleMountainBelt {
    Belt internal _belt;

    event Registered(bytes32[] leaves, bytes32 root);

    function register(bytes32[] memory leaves) external returns (bytes32 root) {
        root = _append(_belt, leaves);
        emit Registered(leaves, root);
    }
}
```

```solidity
import {GrowingDepthMerkleTree} from "merkle-accumulators-0.1.0/contracts/src/GrowingDepthMerkleTree.sol";

contract Registry is GrowingDepthMerkleTree {
    Tree internal _tree;

    event Registered(bytes32 leaf);

    function register(bytes32 leaf) external {
        _append(_tree, leaf);
        emit Registered(leaf);
    }

    function root() external view returns (bytes32 treeRoot) {
        treeRoot = _root(_tree);
    }
}
```

The `_append` of the belt returns the new root, because the append computes it anyway. The `_append` of the tree does not, because its root hashes once on each level, so a contract calls `_root` only when it needs the root.

The empty tree has the empty leaf as its root. Appending the empty leaf reverts with `EmptyLeaf`, because the tree could then have the same root as a shorter tree.

Both contracts have hooks to override, and their NatSpec states the rules:

- `_hashNodes`, in both: hashes two nodes into their parent. The default is keccak256 of the 64 bytes of both nodes.
- `_checkLeaf`, in both: reverts on a leaf that must not be added. The default accepts every leaf.
- `_typicalAppendSize`, in the belt: the append size for which the belt stores its range and belt nodes. The root does not depend on it. The default is 1.
- `_emptyLeaf`, in the tree: the leaf at each position after the last leaf. The default is keccak256 of `merkle-accumulators.empty-leaf`.
- `_emptySubtreeRootTable`, in the tree: precomputed empty subtree roots, none by default. For an expensive node hash, such as Poseidon2, `EmptySubtreeRootTable` in `test/utils/EmptySubtreeRootTable.sol` computes them and writes the override.

## Membership paths

The contracts store only the nodes that later appends need, not the leaves, and emit no events. So a contract that inherits them must publish its leaves in order, as the `Registered` events above do. A client appends these leaves to a `MerkleMountainBelt` or `GrowingDepthMerkleTree` of the [merkle-accumulators](https://github.com/heueristik/merkle-accumulators) Rust crate, which gives the membership path of each leaf. Its default hasher matches the default `_hashNodes` and `_emptyLeaf`, so the path verifies against the root of the contract.
