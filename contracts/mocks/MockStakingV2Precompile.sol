// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/IAlpha.sol";
import "../interfaces/IStakingV2.sol";
import "../interfaces/SubtensorAddresses.sol";

/// @title MockStakingV2Precompile
/// @notice Faithful local Foundry test double for Subtensor StakingPrecompileV2 (`0x...0805`).
contract MockStakingV2Precompile {
    error ZeroAmount();
    error LimitPriceExceeded(uint256 effectivePriceRao, uint256 limitPriceRao);
    error InsufficientStake(uint256 availableAlpha, uint256 requestedAlpha);
    error DuplicateHotkey();
    error NonPayableCall();

    // hotkey => coldkey => netuid => alpha stake (1e-9 units)
    mapping(bytes32 => mapping(bytes32 => mapping(uint256 => uint256))) public stakes;
    mapping(bytes32 => mapping(uint256 => uint256)) public totalHotkeyAlpha;
    mapping(bytes32 => uint256) public totalColdkeyRao;
    mapping(bytes32 => uint256) public totalHotkeyRao;

    uint256 public defaultMinStake = 1_000_000; // 0.001 TAO in rao
    uint256 public nominatorMinRequiredStake = 1_000_000;

    function mockColdkey(address evmAddr) public pure returns (bytes32) {
        return keccak256(abi.encodePacked("evm:", evmAddr));
    }

    function addStake(bytes32 hotkey, uint256 amount, uint256 netuid) external payable {
        _addStakeInternal(hotkey, amount, type(uint256).max, netuid);
    }

    function addStakeLimit(
        bytes32 hotkey,
        uint256 amount,
        uint256 limit_price,
        bool allow_partial,
        uint256 netuid
    ) external payable {
        allow_partial; // mock executes full fill when within limit
        _addStakeInternal(hotkey, amount, limit_price, netuid);
    }

    function _addStakeInternal(bytes32 hotkey, uint256 amountRao, uint256 limitPriceRao, uint256 netuid) internal {
        if (amountRao == 0) revert ZeroAmount();
        uint64 amount64 = uint64(amountRao);
        uint256 alphaOut = IAlpha(SubtensorAddresses.ALPHA).simSwapTaoForAlpha(uint16(netuid), amount64);
        if (alphaOut == 0) revert ZeroAmount();

        // Effective price = amountRao * 1e9 / alphaOut
        uint256 effectivePrice = (amountRao * 1e9) / alphaOut;
        if (effectivePrice > limitPriceRao) {
            revert LimitPriceExceeded(effectivePrice, limitPriceRao);
        }

        bytes32 coldkey = mockColdkey(msg.sender);
        stakes[hotkey][coldkey][netuid] += alphaOut;
        totalHotkeyAlpha[hotkey][netuid] += alphaOut;
        totalColdkeyRao[coldkey] += amountRao;
        totalHotkeyRao[hotkey] += amountRao;
    }

    function removeStake(bytes32 hotkey, uint256 amountAlpha, uint256 netuid) external payable {
        _removeStakeInternal(hotkey, amountAlpha, 0, netuid);
    }

    function removeStakeLimit(
        bytes32 hotkey,
        uint256 amountAlpha,
        uint256 limit_price,
        bool allow_partial,
        uint256 netuid
    ) external payable {
        allow_partial;
        _removeStakeInternal(hotkey, amountAlpha, limit_price, netuid);
    }

    function _removeStakeInternal(bytes32 hotkey, uint256 amountAlpha, uint256 minPriceRao, uint256 netuid) internal {
        if (amountAlpha == 0) revert ZeroAmount();
        bytes32 coldkey = mockColdkey(msg.sender);
        uint256 avail = stakes[hotkey][coldkey][netuid];
        if (avail < amountAlpha) revert InsufficientStake(avail, amountAlpha);

        uint256 taoOut = IAlpha(SubtensorAddresses.ALPHA).simSwapAlphaForTao(uint16(netuid), uint64(amountAlpha));
        uint256 effectivePrice = amountAlpha > 0 ? (taoOut * 1e9) / amountAlpha : 0;
        if (effectivePrice < minPriceRao) {
            revert LimitPriceExceeded(effectivePrice, minPriceRao);
        }

        stakes[hotkey][coldkey][netuid] = avail - amountAlpha;
        if (totalHotkeyAlpha[hotkey][netuid] >= amountAlpha) {
            totalHotkeyAlpha[hotkey][netuid] -= amountAlpha;
        }
        if (totalColdkeyRao[coldkey] >= taoOut) totalColdkeyRao[coldkey] -= taoOut;
        if (totalHotkeyRao[hotkey] >= taoOut) totalHotkeyRao[hotkey] -= taoOut;
    }

    function removeStakeFull(bytes32 hotkey, uint256 netuid) external payable {
        bytes32 coldkey = mockColdkey(msg.sender);
        uint256 avail = stakes[hotkey][coldkey][netuid];
        if (avail == 0) revert ZeroAmount();
        _removeStakeInternal(hotkey, avail, 0, netuid);
    }

    function moveStakeLimit(
        bytes32 originHotkey,
        bytes32 destinationHotkey,
        uint16 originNetuid,
        uint16 destinationNetuid,
        uint64 alphaAmount,
        uint64 limitPrice,
        bool allowPartial
    ) external {
        // Explicit non-payable interface check (msg.value disallowed in ABI too)
        limitPrice;
        allowPartial;
        if (alphaAmount == 0) revert ZeroAmount();
        bytes32 coldkey = mockColdkey(msg.sender);
        uint256 avail = stakes[originHotkey][coldkey][originNetuid];
        if (avail < alphaAmount) revert InsufficientStake(avail, alphaAmount);
        stakes[originHotkey][coldkey][originNetuid] = avail - alphaAmount;
        stakes[destinationHotkey][coldkey][destinationNetuid] += alphaAmount;
    }

    function getStake(bytes32 hotkey, bytes32 coldkey, uint256 netuid) external view returns (uint256) {
        return stakes[hotkey][coldkey][netuid];
    }

    function getTotalColdkeyStake(bytes32 coldkey) external view returns (uint256) {
        return totalColdkeyRao[coldkey];
    }

    function getTotalColdkeyStakeOnSubnet(bytes32 coldkey, uint256 netuid) external view returns (uint256) {
        return stakes[bytes32(0)][coldkey][netuid];
    }

    function getTotalHotkeyStake(bytes32 hotkey) external view returns (uint256) {
        return totalHotkeyRao[hotkey];
    }

    function getTotalAlphaStaked(bytes32 hotkey, uint256 netuid) external view returns (uint256) {
        return totalHotkeyAlpha[hotkey][netuid];
    }

    function getStakeInfoForColdkeyAndNetuid(
        bytes32 coldkey,
        uint256 netuid,
        bytes32[] calldata hotkeys
    ) external view returns (IStakingV2.StakeInfo[] memory positions) {
        for (uint256 i = 0; i < hotkeys.length; i++) {
            for (uint256 j = i + 1; j < hotkeys.length; j++) {
                if (hotkeys[i] == hotkeys[j]) revert DuplicateHotkey();
            }
        }
        uint256 count = 0;
        for (uint256 i = 0; i < hotkeys.length; i++) {
            if (stakes[hotkeys[i]][coldkey][netuid] > 0) count++;
        }
        positions = new IStakingV2.StakeInfo[](count);
        uint256 k = 0;
        for (uint256 i = 0; i < hotkeys.length; i++) {
            uint256 amt = stakes[hotkeys[i]][coldkey][netuid];
            if (amt > 0) {
                positions[k++] = IStakingV2.StakeInfo({hotkey: hotkeys[i], stake: amt});
            }
        }
    }

    function getDefaultMinStake() external view returns (uint256) {
        return defaultMinStake;
    }

    function getNominatorMinRequiredStake() external view returns (uint256) {
        return nominatorMinRequiredStake;
    }
}
