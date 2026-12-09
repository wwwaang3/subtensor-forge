// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

address constant ISTAKING_V2_ADDRESS = 0x0000000000000000000000000000000000000805;

/// @title IStakingV2
/// @notice Canonical Subtensor StakingPrecompileV2 interface (`0x...0805`).
interface IStakingV2 {
    struct StakeInfo {
        bytes32 hotkey;
        uint256 stake;
    }

    function addStake(bytes32 hotkey, uint256 amount, uint256 netuid) external payable;
    function removeStake(bytes32 hotkey, uint256 amount, uint256 netuid) external payable;
    function moveStake(
        bytes32 origin_hotkey,
        bytes32 destination_hotkey,
        uint256 origin_netuid,
        uint256 destination_netuid,
        uint256 amount
    ) external payable;
    function transferStake(
        bytes32 destination_coldkey,
        bytes32 hotkey,
        uint256 origin_netuid,
        uint256 destination_netuid,
        uint256 amount
    ) external payable;

    function addStakeLimit(
        bytes32 hotkey,
        uint256 amount,
        uint256 limit_price,
        bool allow_partial,
        uint256 netuid
    ) external payable;
    function removeStakeLimit(
        bytes32 hotkey,
        uint256 amount,
        uint256 limit_price,
        bool allow_partial,
        uint256 netuid
    ) external payable;
    function removeStakeFull(bytes32 hotkey, uint256 netuid) external payable;
    function removeStakeFullLimit(bytes32 hotkey, uint256 netuid, uint256 limitPrice) external payable;

    /// @dev Non-payable in V2; attaches exact uint16/uint64 ABI widths.
    function moveStakeLimit(
        bytes32 originHotkey,
        bytes32 destinationHotkey,
        uint16 originNetuid,
        uint16 destinationNetuid,
        uint64 alphaAmount,
        uint64 limitPrice,
        bool allowPartial
    ) external;

    function burnAlpha(bytes32 hotkey, uint256 amount, uint256 netuid) external payable;
    function swapStake(bytes32 hotkey, uint16 originNetuid, uint16 destinationNetuid, uint64 alphaAmount) external;
    function swapStakeLimit(
        bytes32 hotkey,
        uint16 originNetuid,
        uint16 destinationNetuid,
        uint64 alphaAmount,
        uint64 limitPrice,
        bool allowPartial
    ) external;

    function getTotalColdkeyStake(bytes32 coldkey) external view returns (uint256);
    function getTotalColdkeyStakeOnSubnet(bytes32 coldkey, uint256 netuid) external view returns (uint256);
    function getTotalHotkeyStake(bytes32 hotkey) external view returns (uint256);
    function getStake(bytes32 hotkey, bytes32 coldkey, uint256 netuid) external view returns (uint256);
    function getStakeInfoForColdkeyAndNetuid(
        bytes32 coldkey,
        uint256 netuid,
        bytes32[] calldata hotkeys
    ) external view returns (StakeInfo[] memory positions);
    function getNominatorMinRequiredStake() external view returns (uint256);
    function getDefaultMinStake() external view returns (uint256 defaultMinStake);
}
