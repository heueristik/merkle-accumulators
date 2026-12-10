// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";

import {GrowingDepthMerkleTree} from "../src/GrowingDepthMerkleTree.sol";

/// @dev Compares the roots of the tree with the roots of the Rust tree of `crates/merkle-accumulators`, which runs as
/// the command `merkle-accumulators-ffi`. `just test-differential` builds the command and runs this test.
contract GrowingDepthMerkleTreeDifferentialTest is Test, GrowingDepthMerkleTree {
    string internal constant _RUST_ACCUMULATORS = "../target/release/merkle-accumulators-ffi";
    uint256 internal constant _MAX_APPEND_COUNT = 64;
    uint256 internal constant _MAX_APPEND_SIZE = 40;

    Tree internal _tree;

    function testFuzz_append_matches_the_rust_tree(bytes32 seed, uint256[] memory sizes) public {
        uint256[] memory appendSizes = new uint256[](Math.min(sizes.length, _MAX_APPEND_COUNT));
        uint256 leafCount = 0;
        for (uint256 i = 0; i < appendSizes.length; ++i) {
            appendSizes[i] = bound(sizes[i], 0, _MAX_APPEND_SIZE);
            leafCount += appendSizes[i];
        }
        bytes32[] memory leaves = new bytes32[](leafCount);
        for (uint256 i = 0; i < leafCount; ++i) {
            leaves[i] = keccak256(abi.encode(seed, i));
        }

        bytes32[] memory rustRoots = _rustRoots(leaves, appendSizes);

        uint256 first = 0;
        for (uint256 append = 0; append < appendSizes.length; ++append) {
            bytes32[] memory batch = new bytes32[](appendSizes[append]);
            for (uint256 i = 0; i < batch.length; ++i) {
                batch[i] = leaves[first + i];
            }
            first += batch.length;
            _append(_tree, batch);
            assertEq(_root(_tree), rustRoots[append], string.concat("append ", vm.toString(append)));
        }
    }

    function _rustRoots(bytes32[] memory leaves, uint256[] memory appendSizes)
        internal
        returns (bytes32[] memory roots)
    {
        string[] memory command = new string[](3);
        command[0] = _RUST_ACCUMULATORS;
        command[1] = "growing-depth-tree-roots";
        command[2] = vm.toString(abi.encode(leaves, appendSizes));
        roots = abi.decode(vm.ffi(command), (bytes32[]));
    }
}
