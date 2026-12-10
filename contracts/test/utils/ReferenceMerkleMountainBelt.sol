// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Bytes} from "@openzeppelin-contracts-5.7.0/utils/Bytes.sol";

import {MerkleMountainBelt} from "../../src/MerkleMountainBelt.sol";

/// @dev Computes the root of a Merkle Mountain Belt step by step as the paper defines it, with no stored nodes, no bit
/// tricks, and the node hash of the belt. A test pushes each leaf, so that a root costs only the hashes of its bagging.
abstract contract ReferenceMerkleMountainBelt is MerkleMountainBelt {
    /// @dev The mountains after `leafCount` steps, from the oldest to the newest.
    struct Mountains {
        uint256 leafCount;
        uint256 count;
        // Room for the mountains of any leaf count below 2^64, plus the leaf that a step adds before it merges.
        bytes32[66] peaks;
        uint256[66] heights;
    }

    bytes32 internal constant _REFERENCE_EMPTY_ROOT = bytes32(0);

    error MountainCountMismatch(uint256 mountainCount, uint256 bitCount);

    /// @dev Appends the leaves after the last leaf of the belt, and pushes the same leaves to the mountains.
    function _appendNext(Belt storage belt, Mountains memory mountains, uint256 size)
        internal
        returns (bytes32 appendRoot)
    {
        bytes32[] memory leaves = _leaves(_leafCount(belt) + 1, size);
        for (uint256 i = 0; i < size; ++i) {
            _push(mountains, leaves[i]);
        }
        appendRoot = _append(belt, leaves);
    }

    /// @dev Appends the leaf as a mountain of height 0; step n then merges the rightmost two mountains of height
    /// ν2(n + 1), unless n + 1 is a power of two.
    function _push(Mountains memory mountains, bytes32 leaf) internal view {
        uint256 leafNumber = ++mountains.leafCount;
        mountains.peaks[mountains.count] = leaf;
        mountains.heights[mountains.count] = 0;
        ++mountains.count;

        uint256 next = leafNumber + 1;
        if (next & leafNumber == 0) return;
        uint256 height = 0;
        while ((next >> height) & 1 == 0) {
            ++height;
        }
        uint256 right = mountains.count - 1;
        while (!(mountains.heights[right] == height && mountains.heights[right - 1] == height)) {
            --right;
        }
        mountains.peaks[right - 1] = _hashNodes(mountains.peaks[right - 1], mountains.peaks[right]);
        mountains.heights[right - 1] = height + 1;
        for (uint256 i = right; i + 1 < mountains.count; ++i) {
            mountains.peaks[i] = mountains.peaks[i + 1];
            mountains.heights[i] = mountains.heights[i + 1];
        }
        --mountains.count;
    }

    function _referenceRoot(Mountains memory mountains) internal view returns (bytes32 beltRoot) {
        if (mountains.leafCount == 0) return _REFERENCE_EMPTY_ROOT;

        // The bits of the leaf count plus one below its top bit, from the top: one bit for each mountain.
        uint256 bitsOfNext = mountains.leafCount + 1;
        uint256 bitCount = _bitCountBelowTop(bitsOfNext);
        if (bitCount != mountains.count) revert MountainCountMismatch(mountains.count, bitCount);

        bytes32 beltNode;
        bool hasBeltNode;
        bytes32 rangeNode;
        for (uint256 i = 0; i < mountains.count; ++i) {
            if (i == 0) {
                rangeNode = mountains.peaks[0];
            } else if (_startsRange(bitsOfNext, bitCount, i)) {
                beltNode = hasBeltNode ? _hashNodes(beltNode, rangeNode) : rangeNode;
                hasBeltNode = true;
                rangeNode = mountains.peaks[i];
            } else {
                rangeNode = _hashNodes(rangeNode, mountains.peaks[i]);
            }
        }
        beltRoot = hasBeltNode ? _hashNodes(beltNode, rangeNode) : rangeNode;
    }

    /// @dev The number of bits below the top bit, which is the number of mountains.
    function _bitCountBelowTop(uint256 bitsOfNext) internal pure returns (uint256 bitCount) {
        while (bitsOfNext >> (bitCount + 1) != 0) {
            ++bitCount;
        }
    }

    /// @dev Mountain i, counted from the oldest, starts a range if the bit before it is one, and its own bit or the bit
    /// two before it is zero.
    function _startsRange(uint256 bitsOfNext, uint256 bitCount, uint256 i) internal pure returns (bool isStart) {
        uint256 bit = (bitsOfNext >> (bitCount - 1 - i)) & 1;
        uint256 previous = (bitsOfNext >> (bitCount - i)) & 1;
        bool hasTwoBefore = i >= 2;
        uint256 twoBefore = hasTwoBefore ? (bitsOfNext >> (bitCount + 1 - i)) & 1 : 1;
        isStart = previous == 1 && (bit == 0 || twoBefore == 0);
    }

    /// @dev The leaves with the numbers from `first` to `first + count - 1`.
    function _leaves(uint256 first, uint256 count) internal pure returns (bytes32[] memory leaves) {
        leaves = new bytes32[](count);
        for (uint256 i = 0; i < count; ++i) {
            leaves[i] = _leaf(first + i);
        }
    }

    /// @dev Leaf number i of the code of the paper: keccak256 of i as a SCALE u64, which is 8 little-endian bytes.
    function _leaf(uint256 number) internal pure virtual returns (bytes32 leaf) {
        leaf = keccak256(abi.encodePacked(Bytes.reverseBytes8(bytes8(uint64(number)))));
    }
}
