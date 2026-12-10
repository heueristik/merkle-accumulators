// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {LibString} from "solady-0.1.26/src/utils/LibString.sol";

/// @dev Computes the empty subtree roots of a `GrowingDepthMerkleTree` and writes the source of an
/// `_emptySubtreeRootTable` override that holds them. A test of a tree contract prints the source with
/// `console.log(EmptySubtreeRootTable.source(EmptySubtreeRootTable.compute(_hashNodes, _emptyLeaf(), 64)))`, so that
/// the table holds the roots of the node hash and the empty leaf of that contract.
library EmptySubtreeRootTable {
    /// @dev The empty subtree roots of the levels 0 to `levelCount - 1`.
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

    function source(bytes32[] memory roots) internal pure returns (string memory overrideSource) {
        overrideSource = string.concat(
            "    /// @dev The empty subtree roots of the levels 0 to ", LibString.toString(roots.length - 1), ".\n"
        );
        overrideSource = string.concat(
            overrideSource,
            "    function _emptySubtreeRootTable() internal pure virtual override returns (bytes memory table) {\n"
        );
        for (uint256 level = 0; level < roots.length; ++level) {
            string memory entry = LibString.toHexStringNoPrefix(uint256(roots[level]), 32);
            string memory start = level == 0 ? "        table = hex\"" : "            hex\"";
            overrideSource = string.concat(overrideSource, start, entry);
            overrideSource = string.concat(overrideSource, level + 1 < roots.length ? "\"\n" : "\";\n");
        }
        overrideSource = string.concat(overrideSource, "    }\n");
    }
}
