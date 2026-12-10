// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Test} from "forge-std-1.17.0/src/Test.sol";

import {ReferenceBelt} from "./ReferenceBelt.sol";

contract MerkleMountainBeltTest is Test, ReferenceBelt {
    Belt internal _belt;

    function test_append_of_no_leaves_leaves_the_root_unchanged() public {
        Mountains memory mountains;
        _appendNext(_belt, mountains, 5);
        bytes32 rootBefore = _root(_belt);

        assertEq(_append(_belt, new bytes32[](0)), rootBefore);
        assertEq(_leafCount(_belt), 5);
    }

    function test_append_of_one_leaf_gives_the_leaf_as_root_for_any_leaf() public {
        bytes32[] memory leaves = new bytes32[](1);
        leaves[0] = bytes32(type(uint256).max);

        assertEq(_append(_belt, leaves), leaves[0]);
    }

    function test_append_of_two_leaves_gives_the_keccak256_hash_of_both_leaves() public {
        Mountains memory mountains;
        assertEq(_appendNext(_belt, mountains, 2), keccak256(abi.encodePacked(_leaf(1), _leaf(2))));
    }

    function test_append_of_seven_leaves_gives_one_range() public {
        // Three mountains of heights 2, 1 and 0, and the leaf count plus one, 0b1000, starts no second range.
        bytes32 first = _hashNodes(_hashNodes(_leaf(1), _leaf(2)), _hashNodes(_leaf(3), _leaf(4)));
        bytes32 expected = _hashNodes(_hashNodes(first, _hashNodes(_leaf(5), _leaf(6))), _leaf(7));

        Mountains memory mountains;
        assertEq(_appendNext(_belt, mountains, 7), expected);
    }

    function test_append_of_eleven_leaves_gives_two_ranges() public {
        // Three mountains of heights 3, 1 and 0, and the leaf count plus one, 0b1100, starts a range at the second one.
        bytes32 left = _hashNodes(_hashNodes(_leaf(1), _leaf(2)), _hashNodes(_leaf(3), _leaf(4)));
        bytes32 right = _hashNodes(_hashNodes(_leaf(5), _leaf(6)), _hashNodes(_leaf(7), _leaf(8)));
        bytes32 expected = _hashNodes(_hashNodes(left, right), _hashNodes(_hashNodes(_leaf(9), _leaf(10)), _leaf(11)));

        Mountains memory mountains;
        assertEq(_appendNext(_belt, mountains, 11), expected);
        assertEq(_referenceRoot(mountains), expected);
    }

    function test_append_of_a_single_leaf_matches_the_reference_for_each_leaf_count_up_to_600() public {
        Mountains memory mountains;
        for (uint256 count = 1; count <= 600; ++count) {
            bytes32 leaf = _leaf(count);
            _push(mountains, leaf);
            bytes32 appendRoot = _append(_belt, leaf);
            assertEq(appendRoot, _referenceRoot(mountains), string.concat("count ", vm.toString(count)));
            assertEq(_root(_belt), appendRoot);
        }
    }

    function test_append_reverts_above_the_maximum_leaf_count() public {
        _belt._leafCount = _MAX_LEAF_COUNT;

        vm.expectRevert(abi.encodeWithSelector(LeafCountTooLarge.selector, _MAX_LEAF_COUNT + 1));
        _append(_belt, new bytes32[](1));
    }

    function test_root_of_the_empty_belt_is_zero() public view {
        assertEq(_root(_belt), bytes32(0));
    }

    function test_checkLeaf_accepts_every_leaf_by_default() public view {
        _checkLeaf(bytes32(type(uint256).max));
    }

    function test_typicalAppendSize_is_one_by_default() public view {
        assertEq(_typicalAppendSize(), 1);
    }
}
