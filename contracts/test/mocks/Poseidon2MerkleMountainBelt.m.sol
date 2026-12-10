// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Poseidon2T4} from "privacy-boost-protocol-62a8140/Poseidon2T4.sol";

import {MerkleMountainBelt} from "../../src/MerkleMountainBelt.sol";
import {Poseidon2Nodes} from "../utils/Poseidon2Nodes.sol";

/// @dev A belt with Poseidon2 node hashes and the leaf check that a circuit over the BN254 scalar field needs.
abstract contract Poseidon2MerkleMountainBelt is MerkleMountainBelt {
    error LeafNotInField(bytes32 leaf);

    function _hashNodes(bytes32 left, bytes32 right) internal view virtual override returns (bytes32 parent) {
        parent = Poseidon2Nodes.hash(left, right);
    }

    /// @dev The hash reduces its inputs, so a leaf of the modulus or more would stand for another leaf.
    function _checkLeaf(bytes32 leaf) internal view virtual override {
        if (uint256(leaf) >= Poseidon2T4.PRIME) revert LeafNotInField(leaf);
    }
}
