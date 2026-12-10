// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {EfficientHashLib} from "solady-0.1.26/src/utils/EfficientHashLib.sol";
import {FixedPointMathLib} from "solady-0.1.26/src/utils/FixedPointMathLib.sol";
import {LibBit} from "solady-0.1.26/src/utils/LibBit.sol";

/// @title MerkleMountainBelt
/// @author Heueristik, 2026
/// @notice An append-only list of leaves with a root that commits to all leaves, in which the membership path of the
/// k-th newest leaf has at most 2 * log2(k) + 3 nodes (Cevallos, Hambrock and Stewart, "The Merkle Mountain Belt",
/// arXiv 2511.13582).
/// @dev The belt stores the peaks, and only those range and belt nodes that an append of `_typicalAppendSize()` leaves
/// does not change.
///
/// WARNING: With the default `_hashNodes`, a leaf that is the keccak256 hash of 64 bytes allows a second preimage
/// attack, because it reads as an inner node and a membership path then proves each half of those bytes as a leaf, so
/// compute each leaf as the hash of data that is not 64 bytes long, or with a hash function other than keccak256.
abstract contract MerkleMountainBelt {
    /// @notice The nodes of the mountain in one slot: its peak, and the range and belt nodes that end at it.
    /// @dev A range node or belt node is valid only for the mountains that `_sharedMountainCount` counts.
    struct Mountain {
        bytes32 peak;
        bytes32 rangeNode;
        bytes32 beltNode;
    }

    /// @notice The belt state: the leaf count and one mountain for each of the 128 slots, two for each height up to 63.
    /// @dev The slot of a mountain is twice its height, plus one unless it is the right one of two of equal height.
    struct Belt {
        uint256 _leafCount;
        Mountain[128] _mountains;
    }

    /// @notice The mountains of one leaf count, from the bits of the leaf count plus one below its top bit.
    /// @dev Each bit position holds one mountain; the mountains run from the top bit position down to position 0.
    struct Shape {
        uint256 mountainCount;
        uint256 heightBits;
        uint256 rangeStartBits;
        uint256 rightOfPairBits;
    }

    /// @notice The root of the belt without leaves.
    /// @dev NOTE: The root of a belt with one leaf is that leaf, so the belt whose only leaf is zero has this root too;
    /// an override of `_checkLeaf` can reject a leaf that is zero.
    bytes32 internal constant _EMPTY_ROOT = bytes32(0);

    /// @notice The largest leaf count, the same as in the Rust crate `merkle-accumulators`, whose belt needs the leaf
    /// count plus one to fit in 64 bits.
    uint256 internal constant _MAX_LEAF_COUNT = type(uint64).max - 1;

    /// @notice Thrown if an append would make the leaf count larger than `_MAX_LEAF_COUNT`.
    /// @param newLeafCount The leaf count that the append would give.
    error LeafCountTooLarge(uint256 newLeafCount);

    /// @notice Appends leaves in their order and returns the new root.
    /// @param belt The belt.
    /// @param leaves The leaves, each accepted by `_checkLeaf`; an empty list leaves the belt unchanged.
    /// @return beltRoot The root after the append.
    function _append(Belt storage belt, bytes32[] memory leaves) internal returns (bytes32 beltRoot) {
        uint256 oldLeafCount = belt._leafCount;
        if (leaves.length == 0) return _root(belt);
        uint256 newLeafCount = oldLeafCount + leaves.length;
        if (newLeafCount > _MAX_LEAF_COUNT) revert LeafCountTooLarge(newLeafCount);

        Shape memory shape = _shape(newLeafCount);
        uint256 typicalAppendSize = _typicalAppendSize();

        // The append merges in memory and writes only the peaks that are left at its end.
        (bytes32[] memory createdPeaks, uint256 createdSlotBits) = _addLeaves(belt, shape, oldLeafCount, leaves);

        uint256 validMountainCount = _sharedMountainCount(oldLeafCount, newLeafCount);
        // The last append stored the nodes of the mountains that an append of the typical append size keeps.
        if (leaves.length != typicalAppendSize) {
            validMountainCount = FixedPointMathLib.min(
                validMountainCount, _sharedMountainCount(oldLeafCount, oldLeafCount + typicalAppendSize)
            );
        }
        beltRoot = _bagAndStore({
            belt: belt,
            shape: shape,
            validMountainCount: FixedPointMathLib.max(validMountainCount, 1),
            keptMountainCount: _sharedMountainCount(newLeafCount, newLeafCount + typicalAppendSize),
            createdPeaks: createdPeaks,
            createdSlotBits: createdSlotBits
        });

        while (createdSlotBits != 0) {
            uint256 slot = LibBit.ffs(createdSlotBits);
            belt._mountains[slot].peak = createdPeaks[slot];
            createdSlotBits &= createdSlotBits - 1;
        }
        belt._leafCount = newLeafCount;
    }

    /// @notice Appends one leaf and returns the new root.
    /// @param belt The belt.
    /// @param leaf The leaf, accepted by `_checkLeaf`.
    /// @return beltRoot The root after the append.
    function _append(Belt storage belt, bytes32 leaf) internal returns (bytes32 beltRoot) {
        bytes32[] memory leaves = new bytes32[](1);
        leaves[0] = leaf;
        beltRoot = _append(belt, leaves);
    }

    /// @notice Computes the root of the belt.
    /// @param belt The belt.
    /// @return beltRoot The root, or `_EMPTY_ROOT` if the belt has no leaves.
    function _root(Belt storage belt) internal view returns (bytes32 beltRoot) {
        uint256 leafCount = belt._leafCount;
        if (leafCount == 0) return _EMPTY_ROOT;

        Shape memory shape = _shape(leafCount);
        uint256 validMountainCount =
            FixedPointMathLib.max(_sharedMountainCount(leafCount, leafCount + _typicalAppendSize()), 1);

        (bytes32 beltNode, bool hasBeltNode, bytes32 rangeNode) = _resumeBagging({
            belt: belt,
            shape: shape,
            validMountainCount: validMountainCount,
            createdPeaks: new bytes32[](0),
            createdSlotBits: 0
        });
        uint256 position = shape.mountainCount - validMountainCount;
        while (position != 0) {
            --position;
            bytes32 peak = belt._mountains[_slot(shape, position)].peak;
            if ((shape.rangeStartBits >> position) & 1 == 1) {
                beltNode = hasBeltNode ? _hashNodes(beltNode, rangeNode) : rangeNode;
                hasBeltNode = true;
                rangeNode = peak;
            } else {
                rangeNode = _hashNodes(rangeNode, peak);
            }
        }
        beltRoot = hasBeltNode ? _hashNodes(beltNode, rangeNode) : rangeNode;
    }

    /// @notice Returns the number of leaves in the belt.
    /// @param belt The belt.
    /// @return leafCount The number of leaves.
    function _leafCount(Belt storage belt) internal view returns (uint256 leafCount) {
        leafCount = belt._leafCount;
    }

    /// @notice Hashes two nodes into their parent.
    /// @param left The left node.
    /// @param right The right node.
    /// @return parent The parent node.
    /// @dev The default is keccak256 of the 64 bytes of both nodes, so no leaf may be the keccak256 hash of 64 bytes.
    ///
    /// IMPORTANT: An override must be collision resistant and must not change while a belt holds leaves; if it
    /// reduces its inputs modulo a prime, as a field hash does, `_checkLeaf` must reject each leaf that is not below
    /// the prime, or two lists of leaves can have the same root.
    function _hashNodes(bytes32 left, bytes32 right) internal view virtual returns (bytes32 parent) {
        parent = EfficientHashLib.hash(left, right);
    }

    /// @notice Reverts if a leaf must not be in the belt; an append calls it for each leaf before it changes the belt.
    /// @param leaf The leaf.
    /// @dev The default accepts every leaf.
    function _checkLeaf(bytes32 leaf) internal view virtual {
        // NOTE: The statement only marks the parameter as used, since the default check accepts every leaf.
        // slither-disable-next-line redundant-statements
        leaf;
    }

    /// @notice Returns the append size for which the belt stores the range and belt nodes.
    /// @return size The number of leaves of a typical append.
    /// @dev Any size gives the same root; the size must be at least 1 and must not change while a belt holds leaves.
    function _typicalAppendSize() internal view virtual returns (uint256 size) {
        size = 1;
    }

    /// @notice Computes the mountains of a leaf count.
    /// @param leafCount The leaf count, from 1 to `_MAX_LEAF_COUNT`.
    /// @return shape The shape.
    function _shape(uint256 leafCount) internal pure returns (Shape memory shape) {
        unchecked {
            // `leafCount` is at most `_MAX_LEAF_COUNT`, so no operation overflows.
            uint256 bits = leafCount + 1;
            uint256 mountainCount = LibBit.fls(bits);
            uint256 mask = (uint256(1) << mountainCount) - 1;
            shape.mountainCount = mountainCount;
            shape.heightBits = bits;
            // A range starts after a one bit that a zero bit follows on either side.
            shape.rangeStartBits = (bits >> 1) & ~(bits & (bits >> 2)) & mask;
            // Two mountains have equal height where a one bit follows a zero bit.
            shape.rightOfPairBits = ~(bits >> 1) & bits & mask;
        }
    }

    /// @notice Computes the number of leading mountains whose peaks and range starts are the same for two leaf counts.
    /// @param fromLeafCount The smaller leaf count, at most `_MAX_LEAF_COUNT`.
    /// @param toLeafCount The larger leaf count, at most `_MAX_LEAF_COUNT` plus the typical append size.
    /// @return mountainCount The number of leading mountains.
    function _sharedMountainCount(uint256 fromLeafCount, uint256 toLeafCount)
        internal
        pure
        returns (uint256 mountainCount)
    {
        unchecked {
            uint256 fromBits = fromLeafCount + 1;
            uint256 fromMountainCount = LibBit.fls(fromBits);
            uint256 toBits = toLeafCount + 1;
            uint256 changedBits = fromBits ^ toBits;
            if (changedBits >> fromMountainCount == 0) {
                // Same mountain count: the mountains above the highest changed bit keep their height and range start.
                mountainCount = fromMountainCount - 1 - LibBit.fls(changedBits);
            } else if (toBits >> (fromMountainCount + 2) == 0) {
                // One more mountain: a one bit before the new top bit and a zero bit after it keep the height.
                uint256 fromZeros = ~fromBits & ((uint256(1) << fromMountainCount) - 1);
                uint256 leadingOnes = fromMountainCount;
                if (fromZeros != 0) leadingOnes -= 1 + LibBit.fls(fromZeros);
                uint256 toOnes = toBits & ((uint256(1) << (fromMountainCount + 1)) - 1);
                uint256 leadingZeros = toOnes == 0 ? fromMountainCount + 1 : fromMountainCount - LibBit.fls(toOnes);
                mountainCount = FixedPointMathLib.min(leadingOnes, leadingZeros);
            }
        }
    }

    /// @notice Computes the slot of the mountain at a bit position.
    /// @param shape The shape.
    /// @param position The bit position, below the mountain count.
    /// @return slot The slot.
    function _slot(Shape memory shape, uint256 position) internal pure returns (uint256 slot) {
        unchecked {
            uint256 height = position + ((shape.heightBits >> position) & 1);
            slot = 2 * height + 1 - ((shape.rightOfPairBits >> position) & 1);
        }
    }

    /// @notice Computes the root after an append and stores the range and belt nodes that the next append reads.
    /// @param belt The belt.
    /// @param shape The shape of the new leaf count.
    /// @param validMountainCount How many leading mountains have valid stored range and belt nodes, at least 1.
    /// @param keptMountainCount The number of leading mountains whose range and belt nodes the next append reads.
    /// @param createdPeaks The peaks that the append created, by slot.
    /// @param createdSlotBits A bit for each slot in `createdPeaks` that holds a peak.
    /// @return beltRoot The root after the append.
    function _bagAndStore(
        Belt storage belt,
        Shape memory shape,
        uint256 validMountainCount,
        uint256 keptMountainCount,
        bytes32[] memory createdPeaks,
        uint256 createdSlotBits
    ) private returns (bytes32 beltRoot) {
        (bytes32 beltNode, bool hasBeltNode, bytes32 rangeNode) = _resumeBagging({
            belt: belt,
            shape: shape,
            validMountainCount: validMountainCount,
            createdPeaks: createdPeaks,
            createdSlotBits: createdSlotBits
        });
        // The first `keptMountainCount` mountains sit at the positions from `lowestKeptPosition` up.
        uint256 lowestKeptPosition = shape.mountainCount - keptMountainCount;
        uint256 position = shape.mountainCount - validMountainCount;
        while (position != 0) {
            --position;
            uint256 slot = _slot(shape, position);
            bytes32 peak = _peak(belt, createdPeaks, createdSlotBits, slot);
            if ((shape.rangeStartBits >> position) & 1 == 1) {
                beltNode = hasBeltNode ? _hashNodes(beltNode, rangeNode) : rangeNode;
                hasBeltNode = true;
                // The last mountain of the previous range holds the belt node of the ranges up to it.
                if (position >= lowestKeptPosition) belt._mountains[_slot(shape, position + 1)].beltNode = beltNode;
                rangeNode = peak;
            } else {
                rangeNode = _hashNodes(rangeNode, peak);
                if (position >= lowestKeptPosition) belt._mountains[slot].rangeNode = rangeNode;
            }
        }
        beltRoot = hasBeltNode ? _hashNodes(beltNode, rangeNode) : rangeNode;
    }

    /// @notice Checks each leaf with `_checkLeaf`, adds it as a mountain of height 0, and does its merge.
    /// @param belt The belt.
    /// @param shape The shape of the new leaf count.
    /// @param oldLeafCount The leaf count before the append.
    /// @param leaves The leaves.
    /// @return createdPeaks The peaks that the append created and did not merge again, by slot.
    /// @return createdSlotBits A bit for each slot in `createdPeaks` that holds a peak.
    function _addLeaves(Belt storage belt, Shape memory shape, uint256 oldLeafCount, bytes32[] memory leaves)
        private
        view
        returns (bytes32[] memory createdPeaks, uint256 createdSlotBits)
    {
        // No mountain is higher than the mountain count of the new leaf count.
        createdPeaks = new bytes32[](2 * shape.mountainCount + 2);

        uint256 leafNumber = oldLeafCount;
        for (uint256 i = 0; i < leaves.length; ++i) {
            _checkLeaf(leaves[i]);
            ++leafNumber;
            uint256 leafSlot = leafNumber & 1;
            createdPeaks[leafSlot] = leaves[i];
            createdSlotBits |= 1 << leafSlot;

            // Step n merges the two mountains whose height is the number of trailing zero bits of n + 1, unless n + 1
            // is a power of two.
            uint256 bits = leafNumber + 1;
            if (bits & leafNumber != 0) {
                uint256 height = LibBit.ffs(bits);
                uint256 rightSlot = 2 * height;
                bytes32 left = _peak(belt, createdPeaks, createdSlotBits, rightSlot + 1);
                bytes32 right = _peak(belt, createdPeaks, createdSlotBits, rightSlot);
                createdSlotBits &= ~(uint256(3) << rightSlot);

                uint256 mergedSlot = rightSlot + 2 + ((bits >> (height + 1)) & 1);
                createdPeaks[mergedSlot] = _hashNodes(left, right);
                createdSlotBits |= 1 << mergedSlot;
            }
        }
    }

    /// @notice Reads the state of the hashing of the peaks and range nodes from left to right after the last valid
    /// mountain.
    /// @param belt The belt.
    /// @param shape The shape of the current leaf count.
    /// @param validMountainCount How many leading mountains have valid stored range and belt nodes, at least 1.
    /// @param createdPeaks The peaks that the append created, by slot.
    /// @param createdSlotBits A bit for each slot in `createdPeaks` that holds a peak.
    /// @return beltNode The belt node of the ranges before the range of the last valid mountain.
    /// @return hasBeltNode Whether a range comes before the range of the last valid mountain.
    /// @return rangeNode The range node of the last valid mountain.
    /// @dev The oldest mountain starts a range, so its range node is its peak, and a valid mountain count of 1 is
    /// always valid.
    function _resumeBagging(
        Belt storage belt,
        Shape memory shape,
        uint256 validMountainCount,
        bytes32[] memory createdPeaks,
        uint256 createdSlotBits
    ) private view returns (bytes32 beltNode, bool hasBeltNode, bytes32 rangeNode) {
        uint256 position = shape.mountainCount - validMountainCount;
        // The range of the last valid mountain starts at the nearest start bit at or above its position.
        uint256 rangeStartPosition = position + LibBit.ffs(shape.rangeStartBits >> position);

        uint256 slot = _slot(shape, position);
        rangeNode = rangeStartPosition == position
            ? _peak(belt, createdPeaks, createdSlotBits, slot)
            : belt._mountains[slot].rangeNode;
        if (rangeStartPosition + 1 < shape.mountainCount) {
            beltNode = belt._mountains[_slot(shape, rangeStartPosition + 1)].beltNode;
            hasBeltNode = true;
        }
    }

    /// @notice Reads the peak in a slot, from the created peaks if the append created a peak there.
    /// @param belt The belt.
    /// @param createdPeaks The peaks that the append created, by slot.
    /// @param createdSlotBits A bit for each slot in `createdPeaks` that holds a peak.
    /// @param slot The slot.
    /// @return peak The peak.
    function _peak(Belt storage belt, bytes32[] memory createdPeaks, uint256 createdSlotBits, uint256 slot)
        private
        view
        returns (bytes32 peak)
    {
        peak = (createdSlotBits >> slot) & 1 == 1 ? createdPeaks[slot] : belt._mountains[slot].peak;
    }
}
