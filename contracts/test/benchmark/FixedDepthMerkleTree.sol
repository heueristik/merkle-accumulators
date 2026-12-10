// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {MerkleTree} from "@openzeppelin-contracts-5.7.0/utils/structs/MerkleTree.sol";

/// @title FixedDepthMerkleTree
/// @notice A Merkle tree of a fixed depth that adds leaves from left to right: the `MerkleTree` of OpenZeppelin Contracts
/// 5.7.0, with the node hash `_hashNodes` and the empty leaf zero.
abstract contract FixedDepthMerkleTree {
    using MerkleTree for MerkleTree.Bytes32PushTree;

    bytes32 internal constant _EMPTY_LEAF = bytes32(0);

    /// @notice Sets up a tree without leaves.
    /// @param self The tree, which must not be set up yet.
    /// @param depth The number of levels below the root; the tree holds up to 2^depth leaves.
    function _setup(MerkleTree.Bytes32PushTree storage self, uint8 depth) internal {
        self.setup(depth, _EMPTY_LEAF, _hashNodes);
    }

    /// @notice Adds a leaf to the tree.
    /// @param self The tree.
    /// @param leaf The leaf to add.
    /// @return treeRoot The root of the tree after the leaf.
    function _push(MerkleTree.Bytes32PushTree storage self, bytes32 leaf) internal returns (bytes32 treeRoot) {
        (, treeRoot) = self.push(leaf, _hashNodes);
    }

    /// @notice Hashes two nodes into their parent.
    /// @param left The left node.
    /// @param right The right node.
    /// @return parent The parent node.
    function _hashNodes(bytes32 left, bytes32 right) internal view virtual returns (bytes32 parent);
}
