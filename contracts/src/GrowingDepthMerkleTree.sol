// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {EfficientHashLib} from "solady-0.1.26/src/utils/EfficientHashLib.sol";
import {LibBit} from "solady-0.1.26/src/utils/LibBit.sol";
import {LibBytes} from "solady-0.1.26/src/utils/LibBytes.sol";

/// @title GrowingDepthMerkleTree
/// @author Heueristik, 2026
/// @notice An append-only list of leaves with a root that commits to all leaves: a Merkle tree that adds leaves from
/// left to right and adds a level each time it is full, so that its depth is the bit length of the leaf count.
/// @dev The tree stores one left sibling for each level instead of its leaves.
///
/// WARNING: With the default `_hashNodes`, a leaf that is the keccak256 hash of 64 bytes allows a second preimage
/// attack, because it reads as an inner node and a membership path then proves each half of those bytes as a leaf, so
/// compute each leaf as the hash of data that is not 64 bytes long, or with a hash function other than keccak256.
abstract contract GrowingDepthMerkleTree {
    /// @notice The tree state: the leaf count and the left sibling of each level.
    /// @dev The left sibling of a level is valid only if the bit of that level in the leaf count is one.
    struct Tree {
        uint256 _leafCount;
        bytes32[256] _leftSiblings;
    }

    /// @notice Thrown if an append adds the empty leaf, which could give the same root as the tree without that leaf.
    /// @param leafIndex The index of the leaf, counted from 0 at the oldest leaf.
    error EmptyLeaf(uint256 leafIndex);

    /// @notice Appends leaves in their order.
    /// @param tree The tree.
    /// @param leaves The leaves, none of them the empty leaf and each accepted by `_checkLeaf`; an empty list leaves
    /// the tree unchanged.
    /// @dev The append does not compute the root, which hashes once on each level; `_root` computes it.
    function _append(Tree storage tree, bytes32[] memory leaves) internal {
        uint256 leafCount = tree._leafCount;
        bytes32 emptyLeaf = _emptyLeaf();
        for (uint256 i = 0; i < leaves.length; ++i) {
            _addLeaf({tree: tree, leafIndex: leafCount, leaf: leaves[i], emptyLeaf: emptyLeaf});
            ++leafCount;
        }
        tree._leafCount = leafCount;
    }

    /// @notice Appends one leaf.
    /// @param tree The tree.
    /// @param leaf The leaf, not the empty leaf and accepted by `_checkLeaf`.
    /// @dev The append does not compute the root, which hashes once on each level; `_root` computes it.
    function _append(Tree storage tree, bytes32 leaf) internal {
        uint256 leafCount = tree._leafCount;
        _addLeaf({tree: tree, leafIndex: leafCount, leaf: leaf, emptyLeaf: _emptyLeaf()});
        tree._leafCount = leafCount + 1;
    }

    /// @notice Computes the root of the tree.
    /// @param tree The tree.
    /// @return treeRoot The root, or the empty leaf if the tree has no leaves.
    function _root(Tree storage tree) internal view returns (bytes32 treeRoot) {
        treeRoot = _computeRoot(tree, tree._leafCount);
    }

    /// @notice Returns the number of leaves in the tree.
    /// @param tree The tree.
    /// @return leafCount The number of leaves.
    function _leafCount(Tree storage tree) internal view returns (uint256 leafCount) {
        leafCount = tree._leafCount;
    }

    /// @notice Returns the depth of the tree.
    /// @param tree The tree.
    /// @return depth The number of levels below the root: the bit length of the leaf count.
    function _depth(Tree storage tree) internal view returns (uint256 depth) {
        depth = _depthOf(tree._leafCount);
    }

    /// @notice Hashes two nodes into their parent.
    /// @param left The left node.
    /// @param right The right node.
    /// @return parent The parent node.
    /// @dev The default is keccak256 of the 64 bytes of both nodes, so no leaf may be the keccak256 hash of 64 bytes.
    ///
    /// IMPORTANT: An override must be collision resistant and must not change while a tree holds leaves; if it
    /// reduces its inputs modulo a prime, as a field hash does, `_checkLeaf` must reject each leaf that is not below
    /// the prime and `_emptyLeaf` must return a value below it, or two lists of leaves can have the same root.
    function _hashNodes(bytes32 left, bytes32 right) internal view virtual returns (bytes32 parent) {
        parent = EfficientHashLib.hash(left, right);
    }

    /// @notice Reverts if a leaf must not be in the tree; an append calls it for each leaf before it adds the leaf.
    /// @param leaf The leaf.
    /// @dev The default accepts every leaf; an append rejects `_emptyLeaf()` before it calls the check.
    function _checkLeaf(bytes32 leaf) internal view virtual {
        // NOTE: The statement only marks the parameter as used, since the default check accepts every leaf.
        // slither-disable-next-line redundant-statements
        leaf;
    }

    /// @notice Returns the empty leaf, which fills each position after the last leaf, is the root of the tree without
    /// leaves, and makes an append revert.
    /// @return emptyLeaf The empty leaf.
    /// @dev The default is keccak256 of "merkle-accumulators.empty-leaf"; an override must return a constant valid
    /// input of `_hashNodes` that no application uses as a leaf, so no default value such as zero.
    ///
    /// IMPORTANT: A membership path proves the empty leaf at each position after the last leaf, so a verifier
    /// must reject the empty leaf, whose default has a known keccak256 preimage.
    function _emptyLeaf() internal view virtual returns (bytes32 emptyLeaf) {
        emptyLeaf = keccak256("merkle-accumulators.empty-leaf");
    }

    /// @notice Returns a table of precomputed empty subtree roots, 32 bytes for each level from level 0 up.
    /// @return table The empty subtree roots by level, none by default; the root hashes those above the table.
    /// @dev Entry 0 must be `_emptyLeaf()` and each entry above it the node hash of two copies of the entry below; a
    /// table in the code of the contract uses less gas for an expensive node hash, such as Poseidon2.
    function _emptySubtreeRootTable() internal view virtual returns (bytes memory table) {
        table = "";
    }

    /// @notice Checks a leaf, adds it, and stores the root of the subtree that the leaf completes as the left sibling
    /// of its level, but leaves the leaf count to the caller.
    /// @param tree The tree.
    /// @param leafIndex The index of the leaf, which is the leaf count before the leaf.
    /// @param leaf The leaf.
    /// @param emptyLeaf The value of `_emptyLeaf()`.
    function _addLeaf(Tree storage tree, uint256 leafIndex, bytes32 leaf, bytes32 emptyLeaf) private {
        // NOTE: Each leaf needs the check, so the revert in the loop adds no gas to an append that succeeds.
        // forge-lint: disable-next-line(require-revert-in-loop)
        if (leaf == emptyLeaf) revert EmptyLeaf(leafIndex);
        _checkLeaf(leaf);

        bytes32 node = leaf;
        uint256 level = 0;
        uint256 index = leafIndex;
        // The leaf completes one subtree for each trailing one bit of its index.
        while (index & 1 == 1) {
            node = _hashNodes(tree._leftSiblings[level], node);
            index >>= 1;
            ++level;
        }
        tree._leftSiblings[level] = node;
    }

    /// @notice Computes the root for a leaf count.
    /// @param tree The tree.
    /// @param leafCount The leaf count of the tree.
    /// @return treeRoot The root.
    function _computeRoot(Tree storage tree, uint256 leafCount) private view returns (bytes32 treeRoot) {
        bytes32 emptySubtreeRoot = _emptyLeaf();
        if (leafCount == 0) return emptySubtreeRoot;
        bytes memory table = _emptySubtreeRootTable();
        uint256 tableLevelCount = table.length >> 5;

        // The node on each level is the root of the subtree that holds the first empty position, which is an empty
        // subtree up to the lowest one bit of the leaf count.
        uint256 lowestOneLevel = LibBit.ffs(leafCount);
        for (uint256 level = 1; level <= lowestOneLevel; ++level) {
            emptySubtreeRoot = level < tableLevelCount
                ? LibBytes.load(table, level << 5)
                : _hashNodes(emptySubtreeRoot, emptySubtreeRoot);
        }
        bytes32 node = _hashNodes(tree._leftSiblings[lowestOneLevel], emptySubtreeRoot);
        uint256 depth = _depthOf(leafCount);
        for (uint256 level = lowestOneLevel + 1; level < depth; ++level) {
            emptySubtreeRoot = level < tableLevelCount
                ? LibBytes.load(table, level << 5)
                : _hashNodes(emptySubtreeRoot, emptySubtreeRoot);
            node = (leafCount >> level) & 1 == 1
                ? _hashNodes(tree._leftSiblings[level], node)
                : _hashNodes(node, emptySubtreeRoot);
        }
        treeRoot = node;
    }

    /// @notice Computes the depth of a tree with a leaf count.
    /// @param leafCount The leaf count.
    /// @return depth The bit length of the leaf count.
    function _depthOf(uint256 leafCount) private pure returns (uint256 depth) {
        depth = leafCount == 0 ? 0 : LibBit.fls(leafCount) + 1;
    }
}
