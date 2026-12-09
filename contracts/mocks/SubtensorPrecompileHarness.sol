// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/SubtensorAddresses.sol";
import "./MockAlphaPrecompile.sol";
import "./MockMetagraphPrecompile.sol";
import "./MockSubnetPrecompile.sol";
import "./MockStakingV2Precompile.sol";
import "./MockUidLookupPrecompile.sol";
import "./MockPrecompileRegistry.sol";

interface IVmEtch {
    function etch(address target, bytes calldata newRuntimeBytecode) external;
}

/// @title SubtensorPrecompileHarness
/// @notice Drop-in Foundry test harness that mounts canonical Subtensor mocks onto `0x0802..0x0813`.
abstract contract SubtensorPrecompileHarness {
    IVmEtch internal constant VM_ETCH = IVmEtch(address(uint160(uint256(keccak256("hevm cheat code")))));

    bytes32 internal constant SN1_VALIDATOR_HOTKEY =
        0x1111111111111111111111111111111111111111111111111111111111111101;
    bytes32 internal constant SN1_MINER_HOTKEY =
        0x2222222222222222222222222222222222222222222222222222222222222202;

    function etchSubtensorPrecompiles() internal {
        MockMetagraphPrecompile metagraphImpl = new MockMetagraphPrecompile();
        MockSubnetPrecompile subnetImpl = new MockSubnetPrecompile();
        MockStakingV2Precompile stakingV2Impl = new MockStakingV2Precompile();
        MockUidLookupPrecompile uidLookupImpl = new MockUidLookupPrecompile();
        MockAlphaPrecompile alphaImpl = new MockAlphaPrecompile();
        MockPrecompileRegistry registryImpl = new MockPrecompileRegistry();

        VM_ETCH.etch(SubtensorAddresses.METAGRAPH, address(metagraphImpl).code);
        VM_ETCH.etch(SubtensorAddresses.SUBNET, address(subnetImpl).code);
        VM_ETCH.etch(SubtensorAddresses.STAKING_V2, address(stakingV2Impl).code);
        VM_ETCH.etch(SubtensorAddresses.UID_LOOKUP, address(uidLookupImpl).code);
        VM_ETCH.etch(SubtensorAddresses.ALPHA, address(alphaImpl).code);
        VM_ETCH.etch(SubtensorAddresses.PRECOMPILE_REGISTRY, address(registryImpl).code);

        MockPrecompileRegistry(SubtensorAddresses.PRECOMPILE_REGISTRY).seedDefaults();
    }

    /// @notice Seeds Finney-calibrated state observed live on block 0x93c424 (SN1, SN8, SN19).
    function seedFinneyMainnetDefaults() internal {
        MockAlphaPrecompile alpha = MockAlphaPrecompile(SubtensorAddresses.ALPHA);
        alpha.setPool(1, 20_395_734_965_705, 3_977_885_844_686_086, 800_000_000_000_000, 1);
        alpha.setPool(8, 12_500_000_000_000, 2_100_000_000_000_000, 420_000_000_000_000, 1);
        alpha.setPool(19, 9_800_000_000_000, 1_900_000_000_000_000, 350_000_000_000_000, 1);

        MockSubnetPrecompile subnet = MockSubnetPrecompile(SubtensorAddresses.SUBNET);
        subnet.setSubnetConfig(1, 32_767, 7_200, false, true, 500_000_000, 100_000_000_000);
        subnet.setSubnetConfig(8, 32_767, 5_000, true, true, 500_000_000, 100_000_000_000);
        subnet.setSubnetConfig(19, 32_767, 5_000, true, false, 500_000_000, 100_000_000_000);

        MockMetagraphPrecompile metagraph = MockMetagraphPrecompile(SubtensorAddresses.METAGRAPH);
        metagraph.setUidCount(1, 256);
        metagraph.setUidCount(8, 256);
        metagraph.setUidCount(19, 256);
        metagraph.setNeuron(1, 0, SN1_VALIDATOR_HOTKEY, bytes32(uint256(0xA1)), 150_000_000_000_000, true, 64_500, true);
        metagraph.setNeuron(1, 1, SN1_MINER_HOTKEY, bytes32(uint256(0xB2)), 0, false, 0, true);
    }
}
