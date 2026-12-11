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

/// @dev Measures the gas of appends with Poseidon2 node hashes and with keccak256 node hashes, after 2^4 to 2^24
/// leaves. For Poseidon2, each tree fills with keccak256 node hashes, which takes less time. A write of the value that a
/// slot already holds uses less gas, so after the keccak256 fill the values can be slightly too high.
/// The profile `benchmark` runs each call of a test as its own transaction, so each append starts with cold storage.
contract AppendGasBenchmark is Test {
    string internal constant _GROUP = "AppendGasBenchmark";

    /// @dev The snapshot group of the mean gas of the appends of 1 leaf against the leaf count.
    string internal constant _CURVE_GROUP = "AppendGasCurve";

    /// @dev The most appends after each start count, which cover all positions of the lowest 10 levels.
    uint256 internal constant _MAX_APPEND_COUNT = 1024;

    /// @dev The most leaves of one prefill transaction.
    uint256 internal constant _PREFILL_BATCH_SIZE = 128;

    /// @dev The leaves before each start count that the prefill appends one at a time, because a batch stores only the
    /// nodes after its last leaf, so that the measured appends would write lower node slots for the first time.
    uint256 internal constant _SINGLE_APPEND_COUNT = 1024;

    /// @dev The largest exponent of the start counts.
    uint256 internal constant _MAX_EXPONENT = 24;

    function test_gas_of_the_belt_at_typical_append_size_1_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/belt-1",
            tree: new Keccak256Belt(1),
            poseidon2Code: address(new Poseidon2Belt(1)).code,
            capacity: type(uint256).max
        });
    }

    function test_gas_of_the_belt_at_typical_append_size_4_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/belt-4",
            tree: new Keccak256Belt(4),
            poseidon2Code: address(new Poseidon2Belt(4)).code,
            capacity: type(uint256).max
        });
    }

    function test_gas_of_the_growing_depth_tree_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/growing-depth",
            tree: new Keccak256GrowingDepthTree(true),
            poseidon2Code: address(new Poseidon2GrowingDepthTree(true)).code,
            capacity: type(uint256).max
        });
    }

    function test_gas_of_the_growing_depth_tree_without_the_root_with_poseidon2() public {
        _benchmark({
            name: "poseidon2/growing-depth-without-root",
            tree: new Keccak256GrowingDepthTree(false),
            poseidon2Code: address(new Poseidon2GrowingDepthTree(false)).code,
            capacity: type(uint256).max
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

    function test_gas_of_the_fixed_depth_tree_of_depth_8_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(8);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_16_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(16);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_24_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(24);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_32_with_poseidon2() public {
        _benchmarkFixedDepthWithPoseidon2(32);
    }

    function test_gas_of_the_belt_at_typical_append_size_1_with_keccak256() public {
        _benchmark({
            name: "keccak256/belt-1", tree: new Keccak256Belt(1), poseidon2Code: "", capacity: type(uint256).max
        });
    }

    function test_gas_of_the_belt_at_typical_append_size_4_with_keccak256() public {
        _benchmark({
            name: "keccak256/belt-4", tree: new Keccak256Belt(4), poseidon2Code: "", capacity: type(uint256).max
        });
    }

    function test_gas_of_the_growing_depth_tree_with_keccak256() public {
        _benchmark({
            name: "keccak256/growing-depth",
            tree: new Keccak256GrowingDepthTree(true),
            poseidon2Code: "",
            capacity: type(uint256).max
        });
    }

    function test_gas_of_the_growing_depth_tree_without_the_root_with_keccak256() public {
        _benchmark({
            name: "keccak256/growing-depth-without-root",
            tree: new Keccak256GrowingDepthTree(false),
            poseidon2Code: "",
            capacity: type(uint256).max
        });
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_8_with_keccak256() public {
        _benchmarkFixedDepthWithKeccak256(8);
    }

    function test_gas_of_the_fixed_depth_tree_of_depth_16_with_keccak256() public {
        _benchmarkFixedDepthWithKeccak256(16);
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
            capacity: uint256(1) << depth
        });
    }

    function _benchmarkFixedDepthWithKeccak256(uint8 depth) internal {
        _benchmark({
            name: string.concat("keccak256/fixed-depth-", vm.toString(depth)),
            tree: new Keccak256FixedDepthTree(depth),
            poseidon2Code: "",
            capacity: uint256(1) << depth
        });
    }

    /// @dev Measures the appends of 1 leaf in the intervals from 2^(point / 8) to 2^((point + 1) / 8) leaves that fit
    /// into `capacity` leaves, and the appends of 1 and of 4 leaves after 2^4, 2^8, ... leaves. An empty `poseidon2Code`
    /// keeps the keccak256 code of the tree, so the benchmark measures keccak256 node hashes.
    function _benchmark(string memory name, IBenchmarkTree tree, bytes memory poseidon2Code, uint256 capacity)
        internal
    {
        uint256 beforeSetup = vm.snapshotState();
        _etchPoseidon2Code(tree, poseidon2Code);
        uint256 setupGas = tree.setup();
        vm.revertToStateAndDelete(beforeSetup);
        vm.snapshotValue(_GROUP, string.concat(name, "/setup"), setupGas);

        tree.setup();
        uint256 leafCount = 0;
        for (uint256 point = 8 * 4; point <= 8 * _MAX_EXPONENT; ++point) {
            uint256 nextPointCount = _curveLeafCount(point + 1);
            if (nextPointCount > capacity) break;
            uint256 startCount = _curveLeafCount(point);
            _prefill(tree, leafCount, startCount);
            leafCount = startCount;
            (uint256 curveGas,) = _measureGas({
                tree: tree,
                poseidon2Code: poseidon2Code,
                startCount: startCount,
                appendCount: Math.min(_MAX_APPEND_COUNT, nextPointCount - startCount),
                size: 1
            });
            vm.snapshotValue(_CURVE_GROUP, string.concat(name, "/", vm.toString(startCount)), curveGas);
            if (point % (8 * 4) == 0) {
                uint256 exponent = point / 8;
                _measure({name: name, tree: tree, poseidon2Code: poseidon2Code, exponent: exponent, size: 1});
                _measure({name: name, tree: tree, poseidon2Code: poseidon2Code, exponent: exponent, size: 4});
            }
        }
    }

    /// @dev Records the mean and the maximum gas of the appends of `size` leaves after 2^exponent leaves.
    function _measure(
        string memory name,
        IBenchmarkTree tree,
        bytes memory poseidon2Code,
        uint256 exponent,
        uint256 size
    ) internal {
        uint256 startCount = uint256(1) << exponent;
        (uint256 meanGas, uint256 maxGas) = _measureGas({
            tree: tree,
            poseidon2Code: poseidon2Code,
            startCount: startCount,
            appendCount: Math.min(_MAX_APPEND_COUNT, startCount / size),
            size: size
        });
        string memory key = string.concat(name, _workload(exponent, size));
        vm.snapshotValue(_GROUP, string.concat(key, "/mean"), meanGas);
        vm.snapshotValue(_GROUP, string.concat(key, "/max"), maxGas);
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

    /// @dev Returns the mean and the maximum gas of `appendCount` appends of `size` leaves after `startCount` leaves, and
    /// keeps the state of the tree.
    function _measureGas(
        IBenchmarkTree tree,
        bytes memory poseidon2Code,
        uint256 startCount,
        uint256 appendCount,
        uint256 size
    ) internal returns (uint256 meanGas, uint256 maxGas) {
        uint256 beforeAppends = vm.snapshotState();
        _etchPoseidon2Code(tree, poseidon2Code);

        uint256 totalGas = 0;
        uint256 nextLeaf = startCount + 1;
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
        meanGas = totalGas / appendCount;
    }

    function _etchPoseidon2Code(IBenchmarkTree tree, bytes memory poseidon2Code) internal {
        if (poseidon2Code.length != 0) vm.etch(address(tree), poseidon2Code);
    }

    /// @dev Returns 2^(point / 8) rounded to the nearest integer: the leaf count of a point of the curve.
    function _curveLeafCount(uint256 point) internal pure returns (uint256 leafCount) {
        uint256 power = uint256(1) << point;
        leafCount = Math.sqrt(Math.sqrt(Math.sqrt(power)));
        if ((2 * leafCount + 1) ** 8 <= power << 8) ++leafCount;
    }

    /// @dev Returns the part of a snapshot key that names the appends of `size` leaves after 2^exponent leaves.
    function _workload(uint256 exponent, uint256 size) internal pure returns (string memory workload) {
        workload = string.concat("/append-", vm.toString(size), "/2^", vm.toString(exponent));
    }
}
