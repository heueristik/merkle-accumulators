// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";

import {
    IBenchmarkTree,
    Keccak256Belt,
    Keccak256FixedDepthTree,
    Keccak256GrowingDepthTree,
    Poseidon2Belt,
    Poseidon2FixedDepthTree,
    Poseidon2GrowingDepthTree
} from "./BenchmarkTrees.sol";

/// @dev Measures the gas of appends with Poseidon2 node hashes and with keccak256 node hashes, after 2^4 to 2^20
/// leaves. For Poseidon2, each tree fills with keccak256 node hashes, which takes less time. A write of the value that a
/// slot already holds uses less gas, so after the keccak256 fill the values can be slightly too high.
/// The profile `benchmark` runs each call of a test as its own transaction, so each append starts with cold storage.
contract AppendGasBenchmark is Test {
    string internal constant _GROUP = "AppendGasBenchmark";

    /// @dev The most appends after each start count, which cover all positions of the lowest 10 levels.
    uint256 internal constant _MAX_APPEND_COUNT = 1024;

    /// @dev The most leaves of one prefill transaction.
    uint256 internal constant _PREFILL_BATCH_SIZE = 128;

    /// @dev The leaves before each start count that the prefill appends one at a time, because a batch stores only the
    /// nodes after its last leaf, so that the measured appends would write lower node slots for the first time.
    uint256 internal constant _SINGLE_APPEND_COUNT = 1024;

    /// @dev The largest exponent of the start counts.
    uint256 internal constant _MAX_EXPONENT = 20;

    function test_gas_of_the_belt_at_typical_append_size_1_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/belt-1",
            tree: new Keccak256Belt(1),
            poseidon2Code: address(new Poseidon2Belt(1)).code,
            maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_belt_at_typical_append_size_4_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/belt-4",
            tree: new Keccak256Belt(4),
            poseidon2Code: address(new Poseidon2Belt(4)).code,
            maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_growing_depth_tree_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/growing-depth",
            tree: new Keccak256GrowingDepthTree(true),
            poseidon2Code: address(new Poseidon2GrowingDepthTree(true)).code,
            maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_growing_depth_tree_without_the_root_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/growing-depth-without-root",
            tree: new Keccak256GrowingDepthTree(false),
            poseidon2Code: address(new Poseidon2GrowingDepthTree(false)).code,
            maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_one_node_hash() public {
        bytes32 left = keccak256("left");
        bytes32 right = keccak256("right");
        (, uint256 keccak256Gas) = new Keccak256GrowingDepthTree(true).measureNodeHash(left, right);
        vm.snapshotValue(_GROUP, "keccak256/node-hash", keccak256Gas);
        (, uint256 poseidon2Gas) = new Poseidon2GrowingDepthTree(true).measureNodeHash(left, right);
        vm.snapshotValue(_GROUP, "poseidon2/node-hash", poseidon2Gas);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_16_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(16);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_20_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(20);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_24_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(24);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_32_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(32);
    }

    function test_gas_of_the_belt_at_typical_append_size_1_with_keccak256() public {
        _benchmark({
            name: "keccak256/belt-1", tree: new Keccak256Belt(1), poseidon2Code: "", maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_belt_at_typical_append_size_4_with_keccak256() public {
        _benchmark({
            name: "keccak256/belt-4", tree: new Keccak256Belt(4), poseidon2Code: "", maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_growing_depth_tree_with_keccak256() public {
        _benchmark({
            name: "keccak256/growing-depth",
            tree: new Keccak256GrowingDepthTree(true),
            poseidon2Code: "",
            maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_growing_depth_tree_without_the_root_with_keccak256() public {
        _benchmark({
            name: "keccak256/growing-depth-without-root",
            tree: new Keccak256GrowingDepthTree(false),
            poseidon2Code: "",
            maxExponent: _MAX_EXPONENT
        });
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_16_with_keccak256() public {
        _benchmarkFixedDepthWithKeccak256(16);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_20_with_keccak256() public {
        _benchmarkFixedDepthWithKeccak256(20);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_24_with_keccak256() public {
        _benchmarkFixedDepthWithKeccak256(24);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_32_with_keccak256() public {
        _benchmarkFixedDepthWithKeccak256(32);
    }

    function _benchmarkFixedDepthWithPoseidon2(uint8 depth) internal {
        _benchmark({
            name: string.concat("poseidon2/fixed-depth-", vm.toString(depth)),
            tree: new Keccak256FixedDepthTree(depth),
            poseidon2Code: address(new Poseidon2FixedDepthTree(depth)).code,
            maxExponent: depth - 1
        });
    }

    function _benchmarkFixedDepthWithKeccak256(uint8 depth) internal {
        _benchmark({
            name: string.concat("keccak256/fixed-depth-", vm.toString(depth)),
            tree: new Keccak256FixedDepthTree(depth),
            poseidon2Code: "",
            maxExponent: depth - 1
        });
    }

    /// @dev Measures after 2^exponent leaves for the exponents 4, 8, ... up to `maxExponent`, so that a tree of depth
    /// d, with `maxExponent` d - 1, has room for the appends. An empty `poseidon2Code` keeps the keccak256 code of the
    /// tree, so the benchmark measures keccak256 node hashes.
    function _benchmark(string memory name, IBenchmarkTree tree, bytes memory poseidon2Code, uint256 maxExponent)
        internal
    {
        uint256 beforeSetup = vm.snapshotState();
        _etchPoseidon2Code(tree, poseidon2Code);
        uint256 setupGas = tree.setup();
        vm.revertToStateAndDelete(beforeSetup);
        vm.snapshotValue(_GROUP, string.concat(name, "/setup"), setupGas);

        tree.setup();
        uint256 leafCount = 0;
        for (uint256 exponent = 4; exponent <= Math.min(maxExponent, _MAX_EXPONENT); exponent += 4) {
            uint256 startCount = 1 << exponent;
            _prefill(tree, leafCount, startCount);
            leafCount = startCount;
            _measure({name: name, tree: tree, poseidon2Code: poseidon2Code, exponent: exponent, size: 1});
            _measure({name: name, tree: tree, poseidon2Code: poseidon2Code, exponent: exponent, size: 4});
        }
    }

    /// @dev Appends the leaves `bytes32(leafCount + 1)` to `bytes32(newLeafCount)`, the last `_SINGLE_APPEND_COUNT` of
    /// them one at a time.
    function _prefill(IBenchmarkTree tree, uint256 leafCount, uint256 newLeafCount) internal {
        uint256 batchEnd = Math.max(leafCount, Math.saturatingSub(newLeafCount, _SINGLE_APPEND_COUNT));
        for (uint256 count = leafCount; count < batchEnd; count += _PREFILL_BATCH_SIZE) {
            tree.prefill(count + 1, Math.min(_PREFILL_BATCH_SIZE, batchEnd - count));
        }
        for (uint256 count = batchEnd; count < newLeafCount; ++count) {
            tree.prefill(count + 1, 1);
        }
    }

    /// @dev Records the mean and the maximum gas of the appends of `size` leaves after 2^exponent leaves. The appends add
    /// at most 2^exponent leaves, so that the leaf count stays below 2^(exponent + 1).
    function _measure(
        string memory name,
        IBenchmarkTree tree,
        bytes memory poseidon2Code,
        uint256 exponent,
        uint256 size
    ) internal {
        uint256 beforeAppends = vm.snapshotState();
        _etchPoseidon2Code(tree, poseidon2Code);

        uint256 appendCount = Math.min(_MAX_APPEND_COUNT, (uint256(1) << exponent) / size);
        uint256 totalGas = 0;
        uint256 maxGas = 0;
        uint256 nextLeaf = (uint256(1) << exponent) + 1;
        bytes32[] memory leaves = new bytes32[](size);
        for (uint256 i = 0; i < appendCount; ++i) {
            for (uint256 j = 0; j < size; ++j) {
                leaves[j] = bytes32(nextLeaf + j);
            }
            nextLeaf += size;
            (, uint256 gasUsed) = tree.append(leaves);
            totalGas += gasUsed;
            maxGas = Math.max(maxGas, gasUsed);
        }
        vm.revertToStateAndDelete(beforeAppends);

        string memory workload = string.concat("/append-", vm.toString(size), "/2^", vm.toString(exponent));
        string memory key = string.concat(name, workload);
        vm.snapshotValue(_GROUP, string.concat(key, "/mean"), totalGas / appendCount);
        vm.snapshotValue(_GROUP, string.concat(key, "/max"), maxGas);
    }

    function _etchPoseidon2Code(IBenchmarkTree tree, bytes memory poseidon2Code) internal {
        if (poseidon2Code.length != 0) vm.etch(address(tree), poseidon2Code);
    }
}
