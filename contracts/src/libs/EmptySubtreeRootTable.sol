// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {LibString} from "solady-0.1.26/src/utils/LibString.sol";

/// @title EmptySubtreeRootTable
/// @author Heueristik, 2026
/// @notice Computes the empty subtree roots of a `GrowingDepthMerkleTree` and writes the source of an
/// `_emptySubtreeRootTable` override that returns them.
/// @dev The roots hold for one node hash and one empty leaf, so a caller computes them with the hooks of the tree
/// contract that gets the override.
library EmptySubtreeRootTable {
    /// @notice Computes the empty subtree root of each level, from the empty leaf upwards.
    /// @param hashNodes The node hash of the tree, as `_hashNodes`.
    /// @param emptyLeaf The leaf at each position after the last leaf of the tree, as `_emptyLeaf`.
    /// @param levelCount The number of levels, counted from the leaf level.
    /// @return roots The empty subtree roots of the levels 0 to `levelCount - 1`.
    function compute(
        function(bytes32, bytes32) internal view returns (bytes32) hashNodes,
        bytes32 emptyLeaf,
        uint256 levelCount
    ) internal view returns (bytes32[] memory roots) {
        roots = new bytes32[](levelCount);
        roots[0] = emptyLeaf;
        for (uint256 level = 1; level < levelCount; ++level) {
            roots[level] = hashNodes(roots[level - 1], roots[level - 1]);
        }
    }

    /// @notice Writes the Solidity source of an `_emptySubtreeRootTable` override that returns the roots.
    /// @param roots The empty subtree roots, as `compute` returns them.
    /// @return overrideSource The source of the override, for a caller to print and copy into its tree contract.
    function source(bytes32[] memory roots) internal pure returns (string memory overrideSource) {
        // NOTE: The strings are lines of generated source that no caller puts on chain, so their gas does not matter.
        /* solhint-disable gas-small-strings */
        overrideSource = string.concat(
            "    /// @dev The empty subtree roots of the levels 0 to ", LibString.toString(roots.length - 1), ".\n"
        );
        overrideSource = string.concat(
            overrideSource,
            "    function _emptySubtreeRootTable() internal pure virtual override returns (bytes memory table) {\n"
        );
        /* solhint-enable gas-small-strings */
        for (uint256 level = 0; level < roots.length; ++level) {
            string memory entry = LibString.toHexStringNoPrefix(uint256(roots[level]), 32);
            string memory start = level == 0 ? "        table = hex\"" : "            hex\"";
            overrideSource = string.concat(overrideSource, start, entry);
            overrideSource = string.concat(overrideSource, level + 1 < roots.length ? "\"\n" : "\";\n");
        }
        overrideSource = string.concat(overrideSource, "    }\n");
    }
}
