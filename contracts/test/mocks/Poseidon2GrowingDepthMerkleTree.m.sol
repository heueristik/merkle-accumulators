// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

import {Poseidon2T4} from "privacy-boost-protocol-62a8140/Poseidon2T4.sol";

import {GrowingDepthMerkleTree} from "../../src/GrowingDepthMerkleTree.sol";
import {Poseidon2Nodes} from "../utils/Poseidon2Nodes.sol";

/// @dev A growing-depth Merkle tree with Poseidon2 node hashes, and the leaf check and the empty leaf that a circuit
/// over the BN254 scalar field needs. It reads the empty subtree roots from a table that `EmptySubtreeRootTable`
/// writes, because a Poseidon2 node hash uses much gas.
abstract contract Poseidon2GrowingDepthMerkleTree is GrowingDepthMerkleTree {
    error LeafNotInField(bytes32 leaf);

    function _hashNodes(bytes32 left, bytes32 right) internal view virtual override returns (bytes32 parent) {
        parent = Poseidon2Nodes.hash(left, right);
    }

    /// @dev The hash reduces its inputs, so a leaf of the modulus or more would stand for another leaf.
    function _checkLeaf(bytes32 leaf) internal view virtual override {
        if (uint256(leaf) >= Poseidon2T4.PRIME) revert LeafNotInField(leaf);
    }

    /// @dev The default empty leaf, reduced into the field.
    function _emptyLeaf() internal view virtual override returns (bytes32 emptyLeaf) {
        emptyLeaf = bytes32(uint256(super._emptyLeaf()) % Poseidon2T4.PRIME);
    }

    /// @dev The empty subtree roots of the levels 0 to 63.
    function _emptySubtreeRootTable() internal pure virtual override returns (bytes memory table) {
        table = hex"213d986b2967571001666023aa8f2e6ac80658d9eff840d7e4c8e993cff92176"
            hex"277e063a392d77b6179ee483f07a2c0c8d6b876b389cedac9699efcdc94533b4"
            hex"25acf341b19ea4ed46dd0b2f2090f19c16c04f439481e3243d6bdaa57f9c4fdf"
            hex"15bbfa8031886ee6da6b351e2befd07562f0229e7150c687a13685e23e558cc9"
            hex"016879c92ff02bf7c17c4a51f926c265cae30da3e58564760e1935baa5745432"
            hex"0fafac06c18d44a2846e69a8067f31a515961854062c23ec7ffca7302ae3c210"
            hex"2d5a0507778bdce674a924151ce5eb3c3df651a68a2411d618e6bf69c85d5537"
            hex"20b049e834a18957c343829bcb16c0d67eb057e1d9592e6274209ebaf2743f5a"
            hex"067686ade6472d977238eb229fed2bde8d235a83a9c9fa9dbe7cab6b304b1223"
            hex"0e872024dcc444394a21c6ed7cdc1cfaa8c8641fbcaf3930c288731a64287d33"
            hex"097af1c0e697d31aeb17e4c8b40d275bcdec4e7893ce9a4d4dd2c2a4fc721c9f"
            hex"106ae845c7acc4bccff30adee3970502bbbcd1017ae780851f56754368bb4b5e"
            hex"1f7c0ab80de073a3f1cd11a0b5f6e24dafcec9adc24a7e6cdc42909d3797626c"
            hex"0f56ca1d58c79bc2415e1cc9440fd39572d559d40760bc91765f8f9f87967297"
            hex"06c345893a21c7d615f4e446591e9a1c8792b58c67377cebb7ffbbc34dbfacdb"
            hex"2c810a00536a1a35e2c7d4779844060b2b74f7aa2c2affe5e4050d2526b647fa"
            hex"11eb22646c741baba42933dd01223cdc7fe221901a2d61743a2027680421b96a"
            hex"0111108916b9c4c89719593b97ae8ea6ff27b63e6c2ecd14a358e72befd9980f"
            hex"182d1e7366421764a7afeb0a05617c93528ee19d2f6f52e9136dd60b4c8ee8ff"
            hex"231dd2b4e32ce348c8deb2657a9eef72f9b2b0347321f7550a9404b204932d34"
            hex"0a3e5fd41548ba5e0aa88008fc8a48d958d553cdd5bea6b5ee75a99f01e2486e"
            hex"0a22da9118e3a78a5a6baa5e3f061f236e5709c3b5b2bd514658b1396f2748e2"
            hex"2db0aaa301bba6e619267d7252dadf2752ef0a6c8122166875394784b0065a6c"
            hex"28b672ddb6b1cad9cfad029f376c6e4427529b632eee1c93e192be0ca598a0dc"
            hex"06e909dedca9f99fcc6ee095931453439c613d3335369b0b36cbd82afa98c458"
            hex"2f4b3f3d9c620677aa18d74dd9870de77d5d31eaba3de1602ab5ba3a3ea31206"
            hex"207200fb6ab0ee366d1caec9b33a077504a173148fc72f01178ac22dc1171bfe"
            hex"1a31dfa1fba33a1b7e17f318d4710a19d545fa301fa830dba8a8da5b189b4a34"
            hex"0ee002d32b4782c4d226e1ef7fc094975cf6031d875f25f2f0c0ef746fb10aee"
            hex"0fa41b428d23b74496818a4ef0c27fc7a5c7c9523b1110d0c40d826002f18b3f"
            hex"0f318ed8c29b18410723a7b6f5cd0fbb435bf171e0311659917bdfd264bd1aa1"
            hex"1b1c7f72199789e31058f7a01372527ae5949339974889615767e1250fa210b5"
            hex"088c83239963bea1440f03aa2db2bffb8abfbf28d6f75d90457d6e8e83b22362"
            hex"0a1e1fcde232f856dd08b72cf6b86ab7c988750be50af060682ce29fdf87f1d5"
            hex"0482156c4113d205f2168e6883f7770f01c2c6bb293c600b26ad737fd23259f3"
            hex"2322e46e9e3cd087becc86f0c93c736bcdf0ddc4699558460e0adc90ab790faf"
            hex"2b4dbea3321ff3bbd4290f2f9b2936013bc5af444550a818917f4590c3f0056d"
            hex"066260ea7bc592ff55c0069f8372e71997f007bc6a62285c9d6fdcf56cfc25bd"
            hex"0286b48e30c3d3ac37d48c2ca3eb92b2b793c51df47d4787eac271bdf2142740"
            hex"13081a5b121e46fa10f4a819fbcb76a5c2aae9866119a6ac527b4949384746cd"
            hex"06195cdb41b4145fb5764fa0edcb99c493b939fa8d765042cd6bf272681e2f47"
            hex"25bb045fff03f31133ab3d3f2a749146a0145e0130f4e92204766a403ab027ce"
            hex"2abad361192f655bfebd4920e05ef3b234a2c759a0b301a5619f4a389481e4a6"
            hex"0b02f0f3da507ac841d2c46e5bd38b432c114a33eb0f0b1b00aa65278d0ed2ec"
            hex"27cbe3741af6daf0178047fc7b5b9ab9429b71ba888b930d3f2d3ddaf84bed80"
            hex"1334a60e6843063098e8c3b052510a8eb5ce84c514caa1fe30229d59da959612"
            hex"06b4d8c71e4bb7f1ec179b49e5af831b4dcf0e91b23931b64adba8e526044af9"
            hex"1315edd4c2ec996273bb0d333b5ea451ff3d10625de952d7c96fe1625d442d32"
            hex"101eedf73b0f4084ee7c22ddfa20b8c2d2d5baa72fb122d85dcab71cb3731567"
            hex"2860f17a6ed83f24366cddfe130d1534d191675bca5d9909c7d698ec0c459ca5"
            hex"1dcf1dda4414db715e9be1be5f5dd0b484e020a1fe0d50a8724be84216e234f4"
            hex"12abf213ca79e0e084bb363ba87e3d07d922f282031af900fff6b904d654dad8"
            hex"2e20da49650bfd2240c64806786af65a4b65f04c329c39486b3ebbf8a1d4ef84"
            hex"272aabb700ed44d60a4cf159659066d9802130d56a533fc8ce5873aebf075eb6"
            hex"14fb15c92beb02fa66e571d2ff5b927ae5d0acfe498a5ec2e4c9e24f644f6935"
            hex"0ad61a6cc0c2e36741694040e7f931fa4311bfc5e666672a650f8464de739220"
            hex"2f8a6a44343bd37d8981ec1f11dc96af54cb455f0460f88fd40b19dc8c5b3dbf"
            hex"2d6ea93db9c738b731a6d7a982d8dfcbe9d32c7f91f44a6dbab41c760ada5edb"
            hex"2183a3004a14fe9f63129f17e2d896d11ffe4b6a4d25c55dc2af6016e5ce2370"
            hex"0e33274ff078e92eb241a5dfbe5cf0ffff69c9f6def56ad8bcb8ffc0573fda2a"
            hex"226cbd9e72603db9ace5795a24aecf6102224a3b09252acc8d61bd00889d3869"
            hex"115f84ac089c964ee1bba39ad0b8d4108a44f3208b0a79e6e1acbe93fcaebeef"
            hex"0062116049dd288659e5596569d469b387a3a200b4252c59b33c644215e950ca"
            hex"0945bc0421729f29710fe1e8bc7bb4bd55bc483bd889853d55285ffbb32ef877";
    }
}
