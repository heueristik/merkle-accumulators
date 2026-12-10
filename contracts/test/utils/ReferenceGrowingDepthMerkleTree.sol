// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {GrowingDepthMerkleTree} from "../../src/GrowingDepthMerkleTree.sol";

/// @dev Computes the root of a growing-depth Merkle tree from all its leaves, with no stored nodes and the node hash of
/// the tree: the root of the perfect binary tree over the leaves and the empty leaves after them, with the smallest
/// width above the leaf count.
abstract contract ReferenceGrowingDepthMerkleTree is GrowingDepthMerkleTree {
    error LeafNumberGivesTheEmptyLeaf(uint256 number);

    function _referenceRoot(bytes32[] memory leaves) internal view returns (bytes32 treeRoot) {
        uint256 width = 1;
        while (width <= leaves.length) {
            width <<= 1;
        }
        bytes32[] memory nodes = new bytes32[](width);
        for (uint256 i = 0; i < leaves.length; ++i) {
            nodes[i] = leaves[i];
        }
        for (uint256 i = leaves.length; i < width; ++i) {
            nodes[i] = _emptyLeaf();
        }
        while (width > 1) {
            width >>= 1;
            for (uint256 i = 0; i < width; ++i) {
                nodes[i] = _hashNodes(nodes[2 * i], nodes[2 * i + 1]);
            }
        }
        treeRoot = nodes[0];
    }

    /// @dev The leaves with the numbers from `first` to `first + count - 1`, none of them the empty leaf.
    function _leaves(uint256 first, uint256 count) internal view returns (bytes32[] memory leaves) {
        bytes32 emptyLeaf = _emptyLeaf();
        leaves = new bytes32[](count);
        for (uint256 i = 0; i < count; ++i) {
            leaves[i] = _leaf(first + i);
            if (leaves[i] == emptyLeaf) revert LeafNumberGivesTheEmptyLeaf(first + i);
        }
    }

    /// @dev The depth of the reference: the number of halvings from the width down to one node.
    function _referenceDepth(uint256 leafCount) internal pure returns (uint256 depth) {
        while (uint256(1) << depth <= leafCount) {
            ++depth;
        }
    }

    /// @dev Leaf number i: keccak256 of i.
    function _leaf(uint256 number) internal pure virtual returns (bytes32 leaf) {
        leaf = keccak256(abi.encode(number));
    }

    /// @dev The first `count` leaves of `leaves`.
    function _prefix(bytes32[] memory leaves, uint256 count) internal pure returns (bytes32[] memory prefix) {
        prefix = new bytes32[](count);
        for (uint256 i = 0; i < count; ++i) {
            prefix[i] = leaves[i];
        }
    }
}
