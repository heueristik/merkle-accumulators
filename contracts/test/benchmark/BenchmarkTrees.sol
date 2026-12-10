// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Hashes} from "@openzeppelin-contracts-5.7.0/utils/cryptography/Hashes.sol";
import {MerkleTree} from "@openzeppelin-contracts-5.7.0/utils/structs/MerkleTree.sol";

import {GrowingDepthMerkleTree} from "../../src/GrowingDepthMerkleTree.sol";
import {MerkleMountainBelt} from "../../src/MerkleMountainBelt.sol";
import {Poseidon2GrowingDepthMerkleTree} from "../mocks/Poseidon2GrowingDepthMerkleTree.m.sol";
import {Poseidon2MerkleMountainBelt} from "../mocks/Poseidon2MerkleMountainBelt.m.sol";
import {Poseidon2Nodes} from "../utils/Poseidon2Nodes.sol";
import {FixedDepthMerkleTree} from "./FixedDepthMerkleTree.sol";

/// @dev A tree that the benchmark fills and then measures. The keccak256 and Poseidon2 versions of a tree have the same
/// storage layout, so that `vm.etch` can change the node hash of a tree after a keccak256 fill.
interface IBenchmarkTree {
    /// @dev Sets up the tree without leaves and returns the gas of the setup.
    function setup() external returns (uint256 gasUsed);

    /// @dev Appends the leaves `bytes32(first)` to `bytes32(first + count - 1)`.
    function prefill(uint256 first, uint256 count) external;

    /// @dev Appends the leaves and returns the root after them, with the gas of the append and the root; a growing-depth
    /// tree that does not compute the root returns zero as the root. Each tree copies the leaves into memory before it
    /// measures, because the belt takes the leaves in memory.
    function append(bytes32[] calldata leaves) external returns (bytes32 root, uint256 gasUsed);
}

abstract contract BenchmarkBelt is IBenchmarkTree, Poseidon2MerkleMountainBelt {
    uint256 internal immutable _TYPICAL_APPEND_SIZE;

    Belt internal _belt;

    constructor(uint256 typicalAppendSize) {
        _TYPICAL_APPEND_SIZE = typicalAppendSize;
    }

    function prefill(uint256 first, uint256 count) external override {
        bytes32[] memory leaves = new bytes32[](count);
        for (uint256 i = 0; i < count; ++i) {
            leaves[i] = bytes32(first + i);
        }
        _append(_belt, leaves);
    }

    function append(bytes32[] calldata leaves) external override returns (bytes32 root, uint256 gasUsed) {
        bytes32[] memory leavesInMemory = leaves;
        uint256 gasBefore = gasleft();
        root = _append(_belt, leavesInMemory);
        gasUsed = gasBefore - gasleft();
    }

    /// @dev The belt needs no setup.
    function setup() external pure override returns (uint256 gasUsed) {
        gasUsed = 0;
    }

    function _typicalAppendSize() internal view override returns (uint256 size) {
        size = _TYPICAL_APPEND_SIZE;
    }
}

/// @dev The belt with the default hooks of `MerkleMountainBelt`, apart from the typical append size.
contract Keccak256Belt is BenchmarkBelt {
    constructor(uint256 typicalAppendSize) BenchmarkBelt(typicalAppendSize) {}

    function _hashNodes(bytes32 left, bytes32 right) internal view override returns (bytes32 parent) {
        parent = MerkleMountainBelt._hashNodes(left, right);
    }

    function _checkLeaf(bytes32 leaf) internal view override {
        MerkleMountainBelt._checkLeaf(leaf);
    }
}

contract Poseidon2Belt is BenchmarkBelt {
    constructor(uint256 typicalAppendSize) BenchmarkBelt(typicalAppendSize) {}
}

/// @dev The fixed-depth Merkle tree of a depth that the constructor sets, which holds up to 2^depth leaves.
abstract contract BenchmarkFixedDepthTree is IBenchmarkTree, FixedDepthMerkleTree {
    uint8 internal immutable _DEPTH;

    MerkleTree.Bytes32PushTree internal _tree;

    constructor(uint8 depth) {
        _DEPTH = depth;
    }

    function setup() external override returns (uint256 gasUsed) {
        uint256 gasBefore = gasleft();
        _setup(_tree, _DEPTH);
        gasUsed = gasBefore - gasleft();
    }

    function prefill(uint256 first, uint256 count) external override {
        for (uint256 i = 0; i < count; ++i) {
            _push(_tree, bytes32(first + i));
        }
    }

    function append(bytes32[] calldata leaves) external override returns (bytes32 root, uint256 gasUsed) {
        bytes32[] memory leavesInMemory = leaves;
        uint256 gasBefore = gasleft();
        for (uint256 i = 0; i < leavesInMemory.length; ++i) {
            root = _push(_tree, leavesInMemory[i]);
        }
        gasUsed = gasBefore - gasleft();
    }
}

contract Keccak256FixedDepthTree is BenchmarkFixedDepthTree {
    constructor(uint8 depth) BenchmarkFixedDepthTree(depth) {}

    function _hashNodes(bytes32 left, bytes32 right) internal pure override returns (bytes32 parent) {
        parent = Hashes.efficientKeccak256(left, right);
    }
}

contract Poseidon2FixedDepthTree is BenchmarkFixedDepthTree {
    constructor(uint8 depth) BenchmarkFixedDepthTree(depth) {}

    function _hashNodes(bytes32 left, bytes32 right) internal pure override returns (bytes32 parent) {
        parent = Poseidon2Nodes.hash(left, right);
    }
}

/// @dev The growing-depth Merkle tree of `contracts/src`, which adds a level each time a leaf fills it.
abstract contract BenchmarkGrowingDepthTree is IBenchmarkTree, GrowingDepthMerkleTree {
    /// @dev Whether `append` computes the root after the append, as a caller that needs each root does.
    bool internal immutable _COMPUTES_ROOT;

    Tree internal _tree;

    constructor(bool computesRoot) {
        _COMPUTES_ROOT = computesRoot;
    }

    function prefill(uint256 first, uint256 count) external override {
        bytes32[] memory leaves = new bytes32[](count);
        for (uint256 i = 0; i < count; ++i) {
            leaves[i] = bytes32(first + i);
        }
        _append(_tree, leaves);
    }

    function append(bytes32[] calldata leaves) external override returns (bytes32 root, uint256 gasUsed) {
        bytes32[] memory leavesInMemory = leaves;
        uint256 gasBefore = gasleft();
        _append(_tree, leavesInMemory);
        if (_COMPUTES_ROOT) root = _root(_tree);
        gasUsed = gasBefore - gasleft();
    }

    /// @dev Returns one node hash with its gas, which includes the two reads of the gas counter.
    function measureNodeHash(bytes32 left, bytes32 right) external view returns (bytes32 parent, uint256 gasUsed) {
        uint256 gasBefore = gasleft();
        parent = _hashNodes(left, right);
        gasUsed = gasBefore - gasleft();
    }

    /// @dev The tree needs no setup.
    function setup() external pure override returns (uint256 gasUsed) {
        gasUsed = 0;
    }
}

/// @dev The tree with its default hooks: keccak256 node hashes and no table of empty subtree roots.
contract Keccak256GrowingDepthTree is BenchmarkGrowingDepthTree {
    // solhint-disable-next-line no-empty-blocks
    constructor(bool computesRoot) BenchmarkGrowingDepthTree(computesRoot) {}
}

/// @dev The tree with the hooks of `Poseidon2GrowingDepthMerkleTree`, as the Poseidon2 belt has those of
/// `Poseidon2MerkleMountainBelt`.
contract Poseidon2GrowingDepthTree is BenchmarkGrowingDepthTree, Poseidon2GrowingDepthMerkleTree {
    // solhint-disable-next-line no-empty-blocks
    constructor(bool computesRoot) BenchmarkGrowingDepthTree(computesRoot) {}

    function _hashNodes(bytes32 left, bytes32 right)
        internal
        view
        override(GrowingDepthMerkleTree, Poseidon2GrowingDepthMerkleTree)
        returns (bytes32 parent)
    {
        parent = super._hashNodes(left, right);
    }

    function _checkLeaf(bytes32 leaf) internal view override(GrowingDepthMerkleTree, Poseidon2GrowingDepthMerkleTree) {
        super._checkLeaf(leaf);
    }

    function _emptyLeaf()
        internal
        view
        override(GrowingDepthMerkleTree, Poseidon2GrowingDepthMerkleTree)
        returns (bytes32 emptyLeaf)
    {
        emptyLeaf = super._emptyLeaf();
    }

    function _emptySubtreeRootTable()
        internal
        pure
        override(GrowingDepthMerkleTree, Poseidon2GrowingDepthMerkleTree)
        returns (bytes memory table)
    {
        table = super._emptySubtreeRootTable();
    }
}
