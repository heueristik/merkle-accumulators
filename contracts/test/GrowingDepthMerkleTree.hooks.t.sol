// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {Poseidon2T4} from "privacy-boost-protocol-62a8140/Poseidon2T4.sol";

import {GrowingDepthMerkleTree} from "../src/GrowingDepthMerkleTree.sol";
import {Poseidon2GrowingDepthMerkleTree} from "./mocks/Poseidon2GrowingDepthMerkleTree.m.sol";
import {NODE_DOMAIN} from "./Poseidon2Nodes.sol";
import {ReferenceGrowingDepthMerkleTree} from "./ReferenceGrowingDepthMerkleTree.sol";
import {EmptySubtreeRootTable} from "./utils/EmptySubtreeRootTable.sol";

/// @dev Overrides the node hash, the leaf check, the empty leaf and the empty subtree roots with those of Poseidon2. The
/// reference computes its roots with the same hook, so a node that the tree hashes past the hook gives another root.
contract GrowingDepthMerkleTreeHooksTest is Test, ReferenceGrowingDepthMerkleTree, Poseidon2GrowingDepthMerkleTree {
    Tree internal _tree;

    /// @dev An external call, so that a revert undoes the changes of the append.
    function append(bytes32[] calldata leaves) external {
        _append(_tree, leaves);
    }

    function test_append_with_the_poseidon2_hooks_matches_the_reference_for_each_leaf_count_up_to_40() public {
        bytes32[] memory leaves = _leaves(1, 40);
        bytes32[] memory leaf = new bytes32[](1);
        for (uint256 count = 1; count <= leaves.length; ++count) {
            leaf[0] = leaves[count - 1];
            _append(_tree, leaf);
            assertEq(_root(_tree), _referenceRoot(_prefix(leaves, count)), string.concat("count ", vm.toString(count)));
        }
    }

    function test_append_of_one_leaf_gives_the_poseidon2_hash_of_the_node_domain_the_leaf_and_the_empty_leaf() public {
        bytes32[] memory leaves = _leaves(1, 1);

        bytes32 expected = bytes32(Poseidon2T4.hash3(NODE_DOMAIN, uint256(leaves[0]), uint256(_emptyLeaf())));
        _append(_tree, leaves);
        assertEq(_root(_tree), expected);
    }

    function test_append_reverts_on_a_leaf_that_the_leaf_check_rejects_and_leaves_the_tree_unchanged() public {
        bytes32[] memory leaves = _leaves(1, 3);
        leaves[1] = bytes32(Poseidon2T4.PRIME);

        vm.expectRevert(abi.encodeWithSelector(LeafNotInField.selector, leaves[1]));
        this.append(leaves);
        assertEq(_leafCount(_tree), 0);
    }

    function test_emptySubtreeRootTable_holds_the_empty_subtree_roots_of_the_poseidon2_hooks() public view {
        bytes memory table = _emptySubtreeRootTable();

        assertEq(table, abi.encodePacked(EmptySubtreeRootTable.compute(_hashNodes, _emptyLeaf(), table.length / 32)));
        assertEq(table.length, 64 * 32, "the table holds 64 levels");
    }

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

    /// @dev Leaf number i, reduced into the field; for these numbers it is never the empty leaf.
    function _leaf(uint256 number) internal pure override returns (bytes32 leaf) {
        leaf = bytes32(uint256(super._leaf(number)) % Poseidon2T4.PRIME);
    }
}
