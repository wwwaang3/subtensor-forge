// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

address constant ISUBNET_ADDRESS = 0x0000000000000000000000000000000000000803;

/// @title ISubnet
/// @notice Canonical Subtensor SubnetPrecompile interface (`0x...0803`).
interface ISubnet {
    function registerNetwork(bytes32 hotkey) external payable;
    function getServingRateLimit(uint16 netuid) external view returns (uint64);
    function getNetworkRegistrationBlock(uint16 netuid) external view returns (uint64);
    function getRegisteredSubnetCounter(uint16 netuid) external view returns (uint64);
    function getMinDifficulty(uint16 netuid) external view returns (uint64);
    function getMaxDifficulty(uint16 netuid) external view returns (uint64);
    function getWeightsVersionKey(uint16 netuid) external view returns (uint64);
    function getWeightsSetRateLimit(uint16 netuid) external view returns (uint64);
    function getAdjustmentAlpha(uint16 netuid) external view returns (uint64);
    function getMaxWeightLimit(uint16 netuid) external view returns (uint16);
    function getImmunityPeriod(uint16 netuid) external view returns (uint16);
    function getMinAllowedWeights(uint16 netuid) external view returns (uint16);
    function getKappa(uint16 netuid) external view returns (uint16);
    function getRho(uint16 netuid) external view returns (uint16);
    function getActivityCutoff(uint16 netuid) external view returns (uint16);
    function getActivityCutoffFactor(uint16 netuid) external view returns (uint32);
    function getNetworkRegistrationAllowed(uint16 netuid) external view returns (bool);
    function getNetworkPowRegistrationAllowed(uint16 netuid) external view returns (bool);
    function getMinBurn(uint16 netuid) external view returns (uint64);
    function getMaxBurn(uint16 netuid) external view returns (uint64);
    function getDifficulty(uint16 netuid) external view returns (uint64);
    function getBondsMovingAverage(uint16 netuid) external view returns (uint64);
    function getCommitRevealWeightsEnabled(uint16 netuid) external view returns (bool);
    function getLiquidAlphaEnabled(uint16 netuid) external view returns (bool);
    function getLiquidAlphaConsensusMode(uint16 netuid) external view returns (uint8);
    function isSubnetDissolving(uint16 netuid) external view returns (bool);
    function getSubnetDissolutionStatus(
        uint16 netuid
    ) external view returns (bool isDissolving, bool cleanupInProgress, uint8 cleanupPhase);
    function getYuma3Enabled(uint16 netuid) external view returns (bool);
    function getBondsResetEnabled(uint16 netuid) external view returns (bool);
    function getAlphaValues(uint16 netuid) external view returns (uint16, uint16);
    function getCommitRevealWeightsInterval(uint16 netuid) external view returns (uint64);
    function getSubnetGammaEnabled(uint16 netuid) external view returns (bool);
    function getBurnConfig(uint16 netuid) external view returns (uint16 halfLife, uint128 increaseMultiplier);

    function getSubnetMetadata(
        uint16 netuid
    ) external view returns (bytes memory tokenSymbol, bytes32 owner, bytes32 ownerHotkey, uint16 tempo, uint8 recycleOrBurn);

    function getGlobalNetworkLimits()
        external
        view
        returns (
            uint16 minActivityCutoff,
            uint16 adminFreezeWindow,
            uint16 ownerHyperparamRateLimit,
            uint64 dissolveScheduleDuration,
            uint16 subnetLimit,
            uint16 totalNetworks,
            uint64 networkImmunityPeriod,
            uint64 startCallDelay,
            uint64 minNetworkLockCost,
            uint64 lastNetworkLockCost,
            uint64 networkLockReductionInterval,
            uint16 subnetOwnerCut
        );
}
