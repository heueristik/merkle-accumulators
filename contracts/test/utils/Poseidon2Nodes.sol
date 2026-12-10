// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Poseidon2T4} from "privacy-boost-protocol-62a8140/Poseidon2T4.sol";

/// @dev The first input of each node hash, which separates the node hashes from the other Poseidon2 hashes.
uint256 constant NODE_DOMAIN = 9;

library Poseidon2Nodes {
    /// @dev The Poseidon2 hash of the node domain and two nodes over the BN254 scalar field.
    function hash(bytes32 left, bytes32 right) internal pure returns (bytes32 parent) {
        parent = bytes32(Poseidon2T4.hash3(NODE_DOMAIN, uint256(left), uint256(right)));
    }
}
