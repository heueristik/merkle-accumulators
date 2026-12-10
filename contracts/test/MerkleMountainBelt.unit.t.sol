// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Test} from "forge-std-1.17.0/src/Test.sol";

import {ReferenceMerkleMountainBelt} from "./utils/ReferenceMerkleMountainBelt.sol";

contract MerkleMountainBeltTest is Test, ReferenceMerkleMountainBelt {
    Belt internal _belt;

    /// @dev An external call, so that a revert undoes the changes of the append.
    function append(bytes32[] calldata leaves) external {
        _append(_belt, leaves);
    }

    function test_append_of_no_leaves_leaves_the_root_unchanged() public {
        Mountains memory mountains;
        _appendNext(_belt, mountains, 5);
        bytes32 rootBefore = _root(_belt);

        assertEq(_append(_belt, new bytes32[](0)), rootBefore);
        assertEq(_leafCount(_belt), 5);
    }

    function testFuzz_append_of_one_leaf_gives_the_leaf_as_root_for_any_leaf(bytes32 leaf) public {
        bytes32[] memory leaves = new bytes32[](1);
        leaves[0] = leaf;

        assertEq(_append(_belt, leaves), leaf);
    }

    function test_append_of_two_leaves_gives_the_keccak256_hash_of_both_leaves() public {
        Mountains memory mountains;
        assertEq(_appendNext(_belt, mountains, 2), keccak256(abi.encodePacked(_leaf(1), _leaf(2))));
    }

    function test_append_of_seven_leaves_gives_one_range() public {
        bytes32 first = _hashNodes(_hashNodes(_leaf(1), _leaf(2)), _hashNodes(_leaf(3), _leaf(4)));
        bytes32 expected = _hashNodes(_hashNodes(first, _hashNodes(_leaf(5), _leaf(6))), _leaf(7));

        Mountains memory mountains;
        bytes32 appendRoot = _appendNext(_belt, mountains, 7);
        _assertMountains(mountains, [uint256(2), 1, 0], [true, false, false]);
        assertEq(appendRoot, expected);
    }

    function test_append_of_eleven_leaves_gives_two_ranges() public {
        bytes32 left = _hashNodes(_hashNodes(_leaf(1), _leaf(2)), _hashNodes(_leaf(3), _leaf(4)));
        bytes32 right = _hashNodes(_hashNodes(_leaf(5), _leaf(6)), _hashNodes(_leaf(7), _leaf(8)));
        bytes32 expected = _hashNodes(_hashNodes(left, right), _hashNodes(_hashNodes(_leaf(9), _leaf(10)), _leaf(11)));

        Mountains memory mountains;
        bytes32 appendRoot = _appendNext(_belt, mountains, 11);
        _assertMountains(mountains, [uint256(3), 1, 0], [true, true, false]);
        assertEq(appendRoot, expected);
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

    function test_append_reverts_past_the_maximum_leaf_count() public {
        _belt._leafCount = _MAX_LEAF_COUNT;
        bytes32[] memory leaves = new bytes32[](1);

        vm.expectRevert(abi.encodeWithSelector(LeafCountTooLarge.selector, _MAX_LEAF_COUNT + leaves.length));
        this.append(leaves);
    }

    function test_root_of_the_belt_without_leaves_is_zero() public view {
        assertEq(_root(_belt), bytes32(0));
    }

    function testFuzz_checkLeaf_accepts_every_leaf_by_default(bytes32 leaf) public view {
        _checkLeaf(leaf);
    }

    function test_typicalAppendSize_is_one_by_default() public view {
        assertEq(_typicalAppendSize(), 1);
    }

    /// @dev Asserts the height of each of three mountains, from the oldest, and whether the mountain starts a range.
    function _assertMountains(Mountains memory mountains, uint256[3] memory heights, bool[3] memory startsRange)
        internal
        pure
    {
        assertEq(mountains.count, heights.length, "mountain count");
        for (uint256 i = 0; i < heights.length; ++i) {
            assertEq(mountains.heights[i], heights[i], string.concat("height of mountain ", vm.toString(i)));
            bool isStart = i == 0 || _startsRange(mountains.leafCount + 1, mountains.count, i);
            assertEq(isStart, startsRange[i], string.concat("range start at mountain ", vm.toString(i)));
        }
    }
}
