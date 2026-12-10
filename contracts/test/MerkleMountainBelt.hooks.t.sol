// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {Poseidon2T4} from "privacy-boost-protocol-62a8140/Poseidon2T4.sol";

import {MerkleMountainBelt} from "../src/MerkleMountainBelt.sol";
import {Poseidon2MerkleMountainBelt} from "./mocks/Poseidon2MerkleMountainBelt.m.sol";
import {NODE_DOMAIN} from "./Poseidon2Nodes.sol";
import {ReferenceBelt} from "./ReferenceBelt.sol";

/// @dev Overrides the node hash and the leaf check with those of Poseidon2. The reference computes its roots with the
/// same hook, so a node that the belt hashes past the hook gives a different root.
contract MerkleMountainBeltHooksTest is Test, ReferenceBelt, Poseidon2MerkleMountainBelt {
    Belt internal _belt;

    function test_append_with_the_poseidon2_hook_matches_the_reference_for_each_leaf_count_up_to_300() public {
        Mountains memory mountains;
        for (uint256 count = 1; count <= 300; ++count) {
            bytes32 appendRoot = _appendNext(_belt, mountains, 1);
            assertEq(appendRoot, _referenceRoot(mountains), string.concat("count ", vm.toString(count)));
            assertEq(_root(_belt), appendRoot);
        }
    }

    function test_append_of_two_leaves_gives_the_poseidon2_hash_of_the_node_domain_and_both_leaves() public {
        bytes32[] memory leaves = new bytes32[](2);
        leaves[0] = _leaf(1);
        leaves[1] = _leaf(2);

        bytes32 expected = bytes32(Poseidon2T4.hash3(NODE_DOMAIN, uint256(leaves[0]), uint256(leaves[1])));
        assertEq(_append(_belt, leaves), expected);
    }

    function test_append_reverts_on_a_leaf_that_the_leaf_check_rejects_and_leaves_the_belt_unchanged() public {
        bytes32[] memory leaves = new bytes32[](3);
        leaves[0] = _leaf(1);
        leaves[1] = bytes32(Poseidon2T4.PRIME);
        leaves[2] = _leaf(3);

        vm.expectRevert(abi.encodeWithSelector(LeafNotInField.selector, leaves[1]));
        _append(_belt, leaves);
        assertEq(_leafCount(_belt), 0);
    }

    function _hashNodes(bytes32 left, bytes32 right)
        internal
        view
        override(MerkleMountainBelt, Poseidon2MerkleMountainBelt)
        returns (bytes32 parent)
    {
        parent = super._hashNodes(left, right);
    }

    function _checkLeaf(bytes32 leaf) internal view override(MerkleMountainBelt, Poseidon2MerkleMountainBelt) {
        super._checkLeaf(leaf);
    }

    /// @dev The leaf of the paper, reduced into the field.
    function _leaf(uint256 number) internal pure override returns (bytes32 leaf) {
        leaf = bytes32(uint256(super._leaf(number)) % Poseidon2T4.PRIME);
    }
}
