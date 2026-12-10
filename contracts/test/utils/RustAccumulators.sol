// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {CommonBase} from "forge-std-1.17.0/src/Base.sol";

/// @dev Runs the accumulators of the Rust crate `merkle-accumulators` through the program `merkle-accumulators-ffi`,
/// which `just test-differential` builds.
abstract contract RustAccumulators is CommonBase {
    /// @dev The path of the program, relative to `contracts/`, where forge runs the tests.
    string internal constant _RUST_ACCUMULATORS_PROGRAM = "../target/release/merkle-accumulators-ffi";

    /// @dev Returns the root after each append, which the command of the program computes.
    function _rustRoots(string memory command, bytes32[] memory leaves, uint256[] memory appendSizes)
        internal
        returns (bytes32[] memory roots)
    {
        string[] memory commandLine = new string[](3);
        commandLine[0] = _RUST_ACCUMULATORS_PROGRAM;
        commandLine[1] = command;
        commandLine[2] = vm.toString(abi.encode(leaves, appendSizes));
        roots = abi.decode(vm.ffi(commandLine), (bytes32[]));
    }
}
