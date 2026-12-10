// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";

import {MerkleMountainBelt} from "../src/MerkleMountainBelt.sol";
import {RustAccumulators} from "./utils/RustAccumulators.sol";

/// @dev Compares the roots of the belt with the roots of the Rust belt of `crates/merkle-accumulators`.
contract MerkleMountainBeltDifferentialTest is Test, MerkleMountainBelt, RustAccumulators {
    uint256 internal constant _MAX_APPEND_COUNT = 64;
    uint256 internal constant _LARGEST_TYPICAL_APPEND_SIZE = 16;

    Belt internal _belt;
    uint256 internal _fuzzedTypicalAppendSize;

    /// @dev Appends of 0 to 3 times the typical append size, so that some appends read nodes that the belt did not
    /// store.
    function testFuzz_append_matches_the_rust_belt(uint256 typicalAppendSize, bytes32 seed, uint256[] memory sizes)
        public
    {
        _fuzzedTypicalAppendSize = bound(typicalAppendSize, 1, _LARGEST_TYPICAL_APPEND_SIZE);
        uint256[] memory appendSizes = new uint256[](Math.min(sizes.length, _MAX_APPEND_COUNT));
        uint256 leafCount = 0;
        for (uint256 i = 0; i < appendSizes.length; ++i) {
            appendSizes[i] = bound(sizes[i], 0, 3 * _fuzzedTypicalAppendSize);
            leafCount += appendSizes[i];
        }
        bytes32[] memory leaves = new bytes32[](leafCount);
        for (uint256 i = 0; i < leafCount; ++i) {
            leaves[i] = keccak256(abi.encode(seed, i));
        }

        bytes32[] memory rustRoots = _rustRoots("belt-roots", leaves, appendSizes);

        uint256 first = 0;
        for (uint256 append = 0; append < appendSizes.length; ++append) {
            bytes32[] memory batch = new bytes32[](appendSizes[append]);
            for (uint256 i = 0; i < batch.length; ++i) {
                batch[i] = leaves[first + i];
            }
            first += batch.length;
            bytes32 appendRoot = _append(_belt, batch);
            assertEq(appendRoot, rustRoots[append], string.concat("append ", vm.toString(append)));
            assertEq(_root(_belt), appendRoot, string.concat("root after append ", vm.toString(append)));
        }
    }

    function _typicalAppendSize() internal view override returns (uint256 size) {
        size = _fuzzedTypicalAppendSize;
    }
}
