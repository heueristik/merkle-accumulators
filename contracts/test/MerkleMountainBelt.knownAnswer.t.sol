// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";

import {ReferenceMerkleMountainBelt} from "./utils/ReferenceMerkleMountainBelt.sol";

/// @dev Appends the leaves of the code of the paper and compares the root with the roots that the authors publish in
/// `src/cached-keccak-roots.edn` of https://github.com/w3f/merkle-mountain-belt-clj at commit 2290ed7. The crate
/// `merkle-accumulators` also checks the roots after 5, 10 and 15 million leaves.
contract MerkleMountainBeltKnownAnswerTest is Test, ReferenceMerkleMountainBelt {
    /// @dev The leaves of one external call; each call starts with empty memory, so memory does not grow with the count.
    uint256 internal constant _BATCH_SIZE = 1 << 14;

    Belt internal _belt;

    /// @dev Appends the leaves with the numbers from `first` to `first + count - 1`.
    function appendLeaves(uint256 first, uint256 count) external {
        _append(_belt, _leaves(first, count));
    }

    function test_root_after_100_000_leaves_equals_the_published_root() public {
        _assertRootAfter(100_000, 0x63f928832b17f4e4498af4f5bf6b9fdd84c54d5c46e92f41477b5bfc5d11ab1f);
    }

    function test_root_after_1_000_000_leaves_equals_the_published_root() public {
        _assertRootAfter(1_000_000, 0xc5a99416e6d27839d9080188a04e31052e697b2e0c0d5a0ab508c790cfc64a30);
    }

    function _assertRootAfter(uint256 leafCount, bytes32 publishedRoot) internal {
        for (uint256 first = 1; first <= leafCount; first += _BATCH_SIZE) {
            this.appendLeaves(first, Math.min(leafCount - first + 1, _BATCH_SIZE));
            // All batches together use more gas than the gas limit of a test, and one batch uses much less.
            vm.resetGasMetering();
        }
        assertEq(_leafCount(_belt), leafCount);
        assertEq(_root(_belt), publishedRoot);
    }
}
