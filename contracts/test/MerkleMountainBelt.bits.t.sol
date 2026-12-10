// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";

import {ReferenceMerkleMountainBelt} from "./utils/ReferenceMerkleMountainBelt.sol";

/// @dev Compares the bit functions of the belt with plain definitions that read one bit at a time, over the whole range
/// of leaf counts. Mountain p, counted from the newest at position 0, has the height p plus bit p of the leaf count plus
/// one; `test_plainHeight_matches_the_mountains_of_the_reference_up_to_1024` checks this definition.
contract MerkleMountainBeltBitsTest is Test, ReferenceMerkleMountainBelt {
    function test_plainHeight_matches_the_mountains_of_the_reference_up_to_1024() public view {
        Mountains memory mountains;
        for (uint256 count = 1; count <= 1024; ++count) {
            _push(mountains, bytes32(count));
            uint256 next = count + 1;
            assertEq(mountains.count, _bitCountBelowTop(next), string.concat("mountain count of ", vm.toString(count)));
            for (uint256 i = 0; i < mountains.count; ++i) {
                uint256 position = mountains.count - 1 - i;
                assertEq(
                    mountains.heights[i],
                    _plainHeight(next, position),
                    string.concat("count ", vm.toString(count), " mountain ", vm.toString(i))
                );
            }
        }
    }

    function testFuzz_shape_matches_the_plain_definition(uint256 count) public pure {
        count = bound(count, 1, _MAX_LEAF_COUNT);
        uint256 next = count + 1;
        Shape memory shape = _shape(count);

        uint256 mountainCount = _bitCountBelowTop(next);
        assertEq(shape.mountainCount, mountainCount, "one mountain for each bit below the top bit");
        assertEq(shape.heightBits, next);
        for (uint256 position = 0; position < mountainCount; ++position) {
            uint256 oldestIndex = mountainCount - 1 - position;
            assertEq(
                (shape.rangeStartBits >> position) & 1 == 1,
                _plainStartsRange(next, mountainCount, oldestIndex),
                string.concat("range start at position ", vm.toString(position))
            );
            assertEq(
                (shape.rightOfPairBits >> position) & 1 == 1,
                _isRightOfPair(next, mountainCount, position),
                string.concat("right of pair at position ", vm.toString(position))
            );
        }
        assertEq(shape.rangeStartBits >> mountainCount, 0, "no range start above the mountains");
        assertEq(shape.rightOfPairBits >> mountainCount, 0, "no pair above the mountains");
    }

    function testFuzz_slot_matches_the_plain_definition_and_gives_each_mountain_its_own_slot(uint256 count)
        public
        pure
    {
        count = bound(count, 1, _MAX_LEAF_COUNT);
        uint256 next = count + 1;
        Shape memory shape = _shape(count);

        uint256 usedSlots = 0;
        for (uint256 position = 0; position < shape.mountainCount; ++position) {
            uint256 height = _plainHeight(next, position);
            uint256 expected = _isRightOfPair(next, shape.mountainCount, position) ? 2 * height : 2 * height + 1;
            uint256 slot = _slot(shape, position);
            assertEq(slot, expected, string.concat("slot at position ", vm.toString(position)));
            assertLt(slot, 128, "the belt has 128 slots");
            assertEq((usedSlots >> slot) & 1, 0, string.concat("slot ", vm.toString(slot), " is used twice"));
            usedSlots |= 1 << slot;
        }
    }

    function testFuzz_sharedMountainCount_matches_the_plain_definition(uint256 fromLeafCount, uint256 toLeafCount)
        public
        pure
    {
        fromLeafCount = bound(fromLeafCount, 0, _MAX_LEAF_COUNT - 1);
        toLeafCount = bound(toLeafCount, fromLeafCount + 1, _MAX_LEAF_COUNT);

        assertEq(
            _sharedMountainCount(fromLeafCount, toLeafCount), _plainSharedMountainCount(fromLeafCount, toLeafCount)
        );
    }

    /// @dev The belt compares a count with the count of the next append, which a random larger count almost never is.
    function testFuzz_sharedMountainCount_matches_the_plain_definition_for_a_near_count(
        uint256 fromLeafCount,
        uint256 distance
    ) public pure {
        fromLeafCount = bound(fromLeafCount, 0, _MAX_LEAF_COUNT - 1);
        uint256 toLeafCount = fromLeafCount + bound(distance, 1, Math.min(64, _MAX_LEAF_COUNT - fromLeafCount));

        assertEq(
            _sharedMountainCount(fromLeafCount, toLeafCount), _plainSharedMountainCount(fromLeafCount, toLeafCount)
        );
    }

    function test_sharedMountainCount_matches_the_plain_definition_for_each_pair_of_counts_from_0_to_128() public pure {
        for (uint256 fromLeafCount = 0; fromLeafCount < 128; ++fromLeafCount) {
            for (uint256 toLeafCount = fromLeafCount + 1; toLeafCount <= 128; ++toLeafCount) {
                assertEq(
                    _sharedMountainCount(fromLeafCount, toLeafCount),
                    _plainSharedMountainCount(fromLeafCount, toLeafCount),
                    string.concat("from ", vm.toString(fromLeafCount), " to ", vm.toString(toLeafCount))
                );
            }
        }
    }

    /// @dev The number of oldest mountains that have the same height and range start for both counts; mountains with
    /// the same heights before them hold the same leaves.
    function _plainSharedMountainCount(uint256 fromLeafCount, uint256 toLeafCount)
        internal
        pure
        returns (uint256 count)
    {
        uint256 fromNext = fromLeafCount + 1;
        uint256 toNext = toLeafCount + 1;
        uint256 fromMountains = _bitCountBelowTop(fromNext);
        uint256 toMountains = _bitCountBelowTop(toNext);
        while (count < fromMountains && count < toMountains) {
            bool isSameHeight =
                _plainHeight(fromNext, fromMountains - 1 - count) == _plainHeight(toNext, toMountains - 1 - count);
            bool isSameRangeStart =
                _plainStartsRange(fromNext, fromMountains, count) == _plainStartsRange(toNext, toMountains, count);
            if (!isSameHeight || !isSameRangeStart) break;
            ++count;
        }
    }

    /// @dev The oldest mountain starts the first range; the reference reads the bits only for the other mountains.
    function _plainStartsRange(uint256 next, uint256 mountainCount, uint256 oldestIndex)
        internal
        pure
        returns (bool isStart)
    {
        isStart = oldestIndex == 0 || _startsRange(next, mountainCount, oldestIndex);
    }

    function _plainHeight(uint256 next, uint256 position) internal pure returns (uint256 height) {
        height = position + ((next >> position) & 1);
    }

    /// @dev Whether the mountain at the position has an older neighbour of the same height.
    function _isRightOfPair(uint256 next, uint256 mountainCount, uint256 position)
        internal
        pure
        returns (bool isRight)
    {
        isRight = position + 1 < mountainCount && _plainHeight(next, position + 1) == _plainHeight(next, position);
    }
}
