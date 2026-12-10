// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {StdUtils} from "forge-std-1.17.0/src/StdUtils.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";

import {ReferenceMerkleMountainBelt} from "./utils/ReferenceMerkleMountainBelt.sol";

/// @dev Appends to one belt at one typical append size, pushes the same leaves to the reference mountains, and checks
/// the roots after each append.
contract BeltHandler is StdUtils, ReferenceMerkleMountainBelt {
    uint256 internal immutable _TYPICAL_APPEND_SIZE;

    Belt internal _belt;
    Mountains internal _mountains;

    error RootMismatch(uint256 typicalAppendSize, uint256 leafCount, bytes32 appendRoot, bytes32 referenceRoot);

    constructor(uint256 typicalAppendSize) {
        _TYPICAL_APPEND_SIZE = typicalAppendSize;
    }

    /// @dev Appends 1 to 3 times the typical append size, so that some appends read nodes that the belt did not store.
    function append(uint256 size) external {
        Mountains memory mountains = _mountains;
        bytes32 appendRoot = _appendNext(_belt, mountains, bound(size, 1, 3 * _TYPICAL_APPEND_SIZE));
        bytes32 referenceRoot = _referenceRoot(mountains);
        if (appendRoot != referenceRoot || _root(_belt) != referenceRoot) {
            revert RootMismatch({
                typicalAppendSize: _TYPICAL_APPEND_SIZE,
                leafCount: mountains.leafCount,
                appendRoot: appendRoot,
                referenceRoot: referenceRoot
            });
        }
        _mountains = mountains;
    }

    function _typicalAppendSize() internal view override returns (uint256 size) {
        size = _TYPICAL_APPEND_SIZE;
    }
}

contract MerkleMountainBeltInvariantTest is Test {
    uint256 internal constant _LARGEST_TYPICAL_APPEND_SIZE = 16;

    function setUp() public {
        for (uint256 typicalAppendSize = 1; typicalAppendSize <= _LARGEST_TYPICAL_APPEND_SIZE; ++typicalAppendSize) {
            targetContract(address(new BeltHandler(typicalAppendSize)));
        }
    }

    /// @dev Each append of a handler reverts if its root or the stored root differs from the reference, and
    /// `fail_on_revert` turns the revert into a failure.
    // solhint-disable-next-line no-empty-blocks
    function invariant_append_and_root_equal_the_root_of_the_reference() public pure {}
}
