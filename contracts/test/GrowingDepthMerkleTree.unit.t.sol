// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {LibString} from "solady-0.1.26/src/utils/LibString.sol";

import {GrowingDepthMerkleTree} from "../src/GrowingDepthMerkleTree.sol";
import {EmptySubtreeRootTable} from "../src/libs/EmptySubtreeRootTable.sol";
import {ReferenceGrowingDepthMerkleTree} from "./utils/ReferenceGrowingDepthMerkleTree.sol";

/// @dev Runs with the default hooks; the test below runs the same tests with a table of empty subtree roots.
contract GrowingDepthMerkleTreeTest is Test, ReferenceGrowingDepthMerkleTree {
    uint256 internal constant _MAX_APPEND_SIZE = 9;

    Tree internal _tree;

    /// @dev An external call, so that a revert undoes the changes of the append.
    function append(bytes32[] calldata leaves) external {
        _append(_tree, leaves);
    }

    function testFuzz_root_of_one_leaf_is_the_keccak256_hash_of_the_leaf_and_the_empty_leaf(bytes32 leaf) public {
        vm.assume(leaf != _emptyLeaf());
        bytes32[] memory leaves = new bytes32[](1);
        leaves[0] = leaf;

        _append(_tree, leaves);

        assertEq(_root(_tree), keccak256(abi.encodePacked(leaf, _emptyLeaf())));
        assertEq(_depth(_tree), 1);
    }

    function test_append_accepts_the_zero_leaf() public {
        bytes32[] memory leaves = new bytes32[](1);

        _append(_tree, leaves);

        assertEq(_root(_tree), keccak256(abi.encodePacked(bytes32(0), _emptyLeaf())));
    }

    function test_root_of_two_leaves_hashes_the_leaves_with_two_empty_leaves() public {
        bytes32[] memory leaves = _leaves(1, 2);
        bytes32 left = keccak256(abi.encodePacked(leaves[0], leaves[1]));
        bytes32 right = keccak256(abi.encodePacked(_emptyLeaf(), _emptyLeaf()));

        _append(_tree, leaves);

        assertEq(_root(_tree), keccak256(abi.encodePacked(left, right)));
        assertEq(_depth(_tree), 2);
    }

    function test_root_matches_the_reference_after_each_single_leaf_append_up_to_300() public {
        bytes32[] memory leaves = _leaves(1, 300);
        for (uint256 count = 1; count <= leaves.length; ++count) {
            _append(_tree, leaves[count - 1]);
            string memory label = string.concat("count ", vm.toString(count));
            assertEq(_root(_tree), _referenceRoot(_prefix(leaves, count)), label);
            assertEq(_depth(_tree), _referenceDepth(count), label);
            assertEq(_leafCount(_tree), count, label);
        }
    }

    function test_append_of_no_leaves_leaves_the_root_unchanged() public {
        _append(_tree, _leaves(1, 5));
        bytes32 rootBefore = _root(_tree);

        _append(_tree, new bytes32[](0));

        assertEq(_root(_tree), rootBefore);
        assertEq(_leafCount(_tree), 5);
    }

    function test_append_reverts_on_the_empty_leaf_and_leaves_the_tree_unchanged() public {
        _append(_tree, _leaves(1, 3));
        bytes32 rootBefore = _root(_tree);
        bytes32[] memory leaves = _leaves(4, 3);
        leaves[1] = _emptyLeaf();

        vm.expectRevert(abi.encodeWithSelector(EmptyLeaf.selector, 4));
        this.append(leaves);
        assertEq(_root(_tree), rootBefore);
        assertEq(_leafCount(_tree), 3);
    }

    function testFuzz_root_does_not_depend_on_the_split_of_the_leaves_into_appends(uint256[] memory sizes) public {
        uint256 appendCount = sizes.length < 16 ? sizes.length : 16;
        uint256 leafCount = 0;
        for (uint256 i = 0; i < appendCount; ++i) {
            sizes[i] = bound(sizes[i], 0, _MAX_APPEND_SIZE);
            leafCount += sizes[i];
        }
        bytes32[] memory leaves = _leaves(1, leafCount);

        uint256 appended = 0;
        for (uint256 i = 0; i < appendCount; ++i) {
            bytes32[] memory batch = new bytes32[](sizes[i]);
            for (uint256 j = 0; j < batch.length; ++j) {
                batch[j] = leaves[appended + j];
            }
            appended += batch.length;
            _append(_tree, batch);
            assertEq(_root(_tree), _referenceRoot(_prefix(leaves, appended)), vm.toString(i));
        }
    }

    function test_root_of_the_tree_without_leaves_is_the_empty_leaf() public view {
        assertEq(_root(_tree), _emptyLeaf());
        assertEq(_depth(_tree), 0);
    }
}

/// @dev The root reads the lowest 3 levels from the table and hashes the levels above it.
contract GrowingDepthMerkleTreeTableTest is GrowingDepthMerkleTreeTest {
    function _emptySubtreeRootTable() internal view override returns (bytes memory table) {
        table = abi.encodePacked(EmptySubtreeRootTable.compute(_hashNodes, _emptyLeaf(), 3));
    }
}

contract GrowingDepthMerkleTreeHookDefaultsTest is Test, GrowingDepthMerkleTree {
    function testFuzz_checkLeaf_accepts_every_leaf_by_default(bytes32 leaf) public view {
        _checkLeaf(leaf);
    }

    function test_emptyLeaf_is_the_keccak256_hash_of_the_tag_by_default() public view {
        assertEq(_emptyLeaf(), keccak256("merkle-accumulators.empty-leaf"));
    }

    function test_emptySubtreeRootTable_is_empty_by_default() public view {
        assertEq(_emptySubtreeRootTable().length, 0);
    }
}

/// @dev Computes the empty subtree roots with the default hooks of the tree.
contract EmptySubtreeRootTableTest is Test, GrowingDepthMerkleTree {
    function test_EmptySubtreeRootTable_compute_hashes_two_copies_of_the_level_below_from_the_empty_leaf() public view {
        bytes32[] memory roots = EmptySubtreeRootTable.compute(_hashNodes, _emptyLeaf(), 6);

        assertEq(roots.length, 6);
        assertEq(roots[0], _emptyLeaf());
        for (uint256 level = 1; level < roots.length; ++level) {
            assertEq(roots[level], keccak256(abi.encodePacked(roots[level - 1], roots[level - 1])), vm.toString(level));
        }
    }

    function test_EmptySubtreeRootTable_source_lists_each_root_as_a_hex_literal() public view {
        bytes32[] memory roots = EmptySubtreeRootTable.compute(_hashNodes, _emptyLeaf(), 4);
        string memory source = EmptySubtreeRootTable.source(roots);

        for (uint256 level = 0; level < roots.length; ++level) {
            string memory entry = string.concat("hex\"", LibString.toHexStringNoPrefix(uint256(roots[level]), 32), "\"");
            assertTrue(LibString.contains(source, entry), vm.toString(level));
        }
    }
}
