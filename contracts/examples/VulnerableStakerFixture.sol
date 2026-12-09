// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// AUDIT_FIXTURE_DO_NOT_DEPLOY
// Intentionally insecure Bittensor EVM contract used to verify SubtensorForge's 8-rule static analyzer.

interface IStakingV1Legacy {
    function addStake(bytes32 hotkey, uint256 netuid) external payable;
}

interface IStakingV2Unsafe {
    function addStake(bytes32 hotkey, uint256 amount, uint256 netuid) external payable;
    function moveStakeLimit(
        bytes32 originHotkey,
        bytes32 destinationHotkey,
        uint16 originNetuid,
        uint16 destinationNetuid,
        uint64 alphaAmount,
        uint64 limitPrice,
        bool allowPartial
    ) external payable;
}

contract VulnerableStakerFixture {
    address constant STAKING_V1 = 0x0000000000000000000000000000000000000801;
    address constant STAKING_V2 = 0x0000000000000000000000000000000000000805;
    address constant STORAGE_QUERY = 0x0000000000000000000000000000000000000807;

    function bugWeiAsRaoAndUnbounded(bytes32 hotkey, uint256 netuid) external payable {
        // SF-003 + SF-005 + SF-007: raw msg.value (1e18) passed as rao (1e9) without addStakeLimit or dissolving check
        IStakingV2Unsafe(STAKING_V2).addStake(hotkey, msg.value, netuid);
    }

    function bugOneEtherLiteralInRao(bytes32 hotkey, uint256 netuid) external payable {
        // SF-004: 1e18 literal used as rao amount
        IStakingV2Unsafe(STAKING_V2).addStake(hotkey, 1 ether, netuid);
    }

    function bugDeprecatedPrecompiles(bytes32 hotkey, bytes calldata rawKey) external payable {
        // SF-001 + SF-002 + SF-008: deprecated V1 & StorageQuery + unchecked low-level call
        IStakingV1Legacy(STAKING_V1).addStake{value: msg.value}(hotkey, 1);
        STORAGE_QUERY.call(rawKey);
    }

    function bugPayableMoveStakeLimit(bytes32 a, bytes32 b) external payable {
        // SF-006: non-zero value sent to non-payable moveStakeLimit
        IStakingV2Unsafe(STAKING_V2).moveStakeLimit{value: msg.value}(a, b, 1, 8, 1_000_000_000, 1_000_000_000, true);
    }
}
