// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./SubtensorPrecompileHarness.sol";

/// @title FinneyHydratedState
/// @notice Auto-generated from live Bittensor Finney Mainnet block 9684104 (2026-12-09T10:51:13.183Z).
abstract contract FinneyHydratedState is SubtensorPrecompileHarness {
    uint256 internal constant FINNEY_SNAPSHOT_BLOCK = 9684104;
    bytes32 internal constant LIVE_SN1_UID0_HOTKEY = 0x14d14b9b631bf18d8f6b8fcf4d4f2f1328eff7eb9b8d9af5a6010ca96de11a78;

    function seedFinneyHydrated() internal {
        MockAlphaPrecompile alpha = MockAlphaPrecompile(SubtensorAddresses.ALPHA);
        alpha.setPool(1, 20395692654397, 3977900125876244, 2553886569385045, 1);
        alpha.setPool(8, 93672829536555, 2561242198628748, 4175529122662102, 1);
        alpha.setPool(19, 28508241745337, 3792404264467293, 2873302724063169, 1);
        alpha.setPool(64, 187077772408941, 3262456614049890, 3627971382366275, 1);

        MockSubnetPrecompile subnet = MockSubnetPrecompile(SubtensorAddresses.SUBNET);
        subnet.setSubnetConfig(1, 32767, 7200, false, true, 500_000_000, 100_000_000_000);
        subnet.setSubnetConfig(8, 32767, 1200, false, true, 500_000_000, 100_000_000_000);
        subnet.setSubnetConfig(19, 32767, 21600, false, true, 500_000_000, 100_000_000_000);
        subnet.setSubnetConfig(64, 32767, 5000, false, true, 500_000_000, 100_000_000_000);

        MockMetagraphPrecompile metagraph = MockMetagraphPrecompile(SubtensorAddresses.METAGRAPH);
        metagraph.setUidCount(1, 256);
        metagraph.setNeuron(1, 0, 0x14d14b9b631bf18d8f6b8fcf4d4f2f1328eff7eb9b8d9af5a6010ca96de11a78, bytes32(uint256(0xA1)), 150_000_000_000_000, true, 64_500, true);
        metagraph.setUidCount(8, 256);
        metagraph.setUidCount(19, 256);
        metagraph.setUidCount(64, 256);
    }
}
