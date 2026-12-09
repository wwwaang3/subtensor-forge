// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/IAlpha.sol";
import "../interfaces/IMetagraph.sol";
import "../interfaces/ISubnet.sol";
import "../interfaces/IStakingV2.sol";
import "../interfaces/IPrecompileRegistry.sol";
import "../interfaces/SubtensorAddresses.sol";
import "../libraries/TaoUnits.sol";

/// @title SafeAlphaVault
/// @notice Reference Bittensor EVM vault illustrating safe rao/wei scaling, dissolution guards, validator checks, and limit staking.
contract SafeAlphaVault {
    using TaoUnits for uint256;

    error PrecompileDisabled(address precompile);
    error SubnetIsDissolving(uint16 netuid);
    error HotkeyNotActiveValidator(uint16 netuid, uint16 uid);
    error LowValidatorVtrust(uint16 netuid, uint16 uid, uint16 vtrust);
    error SlippageTooHigh(uint256 expectedOut, uint256 minOut, uint256 spotEquivalent);
    error UnrecognizedValidatorHotkey(uint16 netuid, uint16 uid);

    event SafeStakeExecuted(
        address indexed sender,
        uint16 indexed netuid,
        uint16 indexed uid,
        uint64 taoRao,
        uint256 limitPriceRaoPerAlpha,
        uint256 expectedAlphaOut
    );

    uint16 public constant MIN_VTRUST = 32_768; // ~0.50 in u16 fixed scale

    function stakeSafeTaoForAlpha(
        uint16 netuid,
        uint16 validatorUid,
        bytes32 expectedHotkey,
        uint16 maxSlippageBps
    ) external payable returns (uint64 taoRao, uint256 limitPriceRao) {
        // 1. Ensure StakingPrecompileV2 (0x0805) is active in registry
        IPrecompileRegistry.PrecompileStatus memory status = IPrecompileRegistry(
            SubtensorAddresses.PRECOMPILE_REGISTRY
        ).getPrecompileStatus(SubtensorAddresses.STAKING_V2, IStakingV2.addStakeLimit.selector);
        if (status.isDisabled) revert PrecompileDisabled(SubtensorAddresses.STAKING_V2);

        // 2. Abort before committing TAO to a dissolving subnet
        if (ISubnet(SubtensorAddresses.SUBNET).isSubnetDissolving(netuid)) {
            revert SubnetIsDissolving(netuid);
        }

        // 3. Validate live Metagraph status, hotkey identity, and vtrust floor
        IMetagraph metagraph = IMetagraph(SubtensorAddresses.METAGRAPH);
        bytes32 actualHotkey = metagraph.getHotkey(netuid, validatorUid);
        if (actualHotkey == bytes32(0) || actualHotkey != expectedHotkey) {
            revert UnrecognizedValidatorHotkey(netuid, validatorUid);
        }
        if (!metagraph.getValidatorStatus(netuid, validatorUid) || !metagraph.getIsActive(netuid, validatorUid)) {
            revert HotkeyNotActiveValidator(netuid, validatorUid);
        }
        uint16 vtrust = metagraph.getVtrust(netuid, validatorUid);
        if (vtrust < MIN_VTRUST) {
            revert LowValidatorVtrust(netuid, validatorUid, vtrust);
        }

        // 4. Exact 18-decimal EVM wei -> 9-decimal Bittensor rao conversion (reverts on sub-rao dust!)
        taoRao = msg.value.weiToRaoExact();

        // 5. Simulate dTAO AMM quote & enforce limit price + slippage ceiling
        IAlpha alpha = IAlpha(SubtensorAddresses.ALPHA);
        uint256 expectedAlphaOut = alpha.simSwapTaoForAlpha(netuid, taoRao);
        uint256 effectivePrice = (uint256(taoRao) * 1e9) / expectedAlphaOut;
        uint256 spotPrice = alpha.getAlphaPrice(netuid);
        uint256 impactBps = TaoUnits.priceImpactBps(spotPrice, effectivePrice);
        if (impactBps > maxSlippageBps) {
            revert SlippageTooHigh(expectedAlphaOut, impactBps, spotPrice);
        }
        limitPriceRao = TaoUnits.maxLimitPriceRaoPerAlpha(effectivePrice, maxSlippageBps);

        // 6. Execute limit-protected stake on StakingPrecompileV2 (`0x0805`)
        IStakingV2(SubtensorAddresses.STAKING_V2).addStakeLimit{value: 0}(
            expectedHotkey,
            uint256(taoRao),
            limitPriceRao,
            false,
            uint256(netuid)
        );

        emit SafeStakeExecuted(msg.sender, netuid, validatorUid, taoRao, limitPriceRao, expectedAlphaOut);
    }
}
