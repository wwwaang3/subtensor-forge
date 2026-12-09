// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

address constant IALPHA_ADDRESS = 0x0000000000000000000000000000000000000808;

/// @title IAlpha
/// @notice Canonical Subtensor AlphaPrecompile interface (`0x...0808`).
interface IAlpha {
    function getAlphaPrice(uint16 netuid) external view returns (uint256);
    function getMovingAlphaPrice(uint16 netuid) external view returns (uint256);
    function getTaoInPool(uint16 netuid) external view returns (uint64);
    function getAlphaInPool(uint16 netuid) external view returns (uint64);
    function getAlphaOutPool(uint16 netuid) external view returns (uint64);
    function getAlphaIssuance(uint16 netuid) external view returns (uint64);
    function getTaoWeight() external view returns (uint256);
    function simSwapTaoForAlpha(uint16 netuid, uint64 tao) external view returns (uint256);
    function simSwapAlphaForTao(uint16 netuid, uint64 alpha) external view returns (uint256);
    function getSubnetMechanism(uint16 netuid) external view returns (uint16);
    function getRootNetuid() external view returns (uint16);
    function getEMAPriceHalvingBlocks(uint16 netuid) external view returns (uint64);
    function getSubnetVolume(uint16 netuid) external view returns (uint256);
    function getTaoInEmission(uint16 netuid) external view returns (uint256);
    function getAlphaInEmission(uint16 netuid) external view returns (uint256);
    function getAlphaOutEmission(uint16 netuid) external view returns (uint256);
    function getSumAlphaPrice() external view returns (uint256);
    function getCKBurn() external view returns (uint256);
    function setRecycleOrBurn(uint16 netuid, uint8 mode) external;
    function setBurnHalfLife(uint16 netuid, uint16 burnHalfLife) external;
    function setBurnIncreaseMultiplier(uint16 netuid, uint128 rawMultiplier) external;

    function getEmissionAccounting(
        uint16 netuid,
        bytes32 hotkey
    )
        external
        view
        returns (
            uint64 alphaDividends,
            uint64 rootAlphaDividends,
            uint64 lastHotkeyEmission,
            uint64 pendingServerEmission,
            uint64 pendingValidatorEmission,
            uint64 pendingRootAlphaDividends,
            uint64 pendingOwnerCut,
            uint128 minerBurned,
            uint64 raoRecycledForRegistration
        );

    function getSubnetEconomicState(
        uint16 netuid
    )
        external
        view
        returns (
            bool emissionEnabled,
            uint128 rootProportion,
            uint64 excessTao,
            uint64 rootSellTao,
            uint64 protocolAlpha
        );

    function getSubnetFlowState(
        uint16 netuid
    )
        external
        view
        returns (
            int64 taoFlow,
            bool hasTaoFlowEma,
            uint64 taoFlowEmaBlock,
            int128 taoFlowEma,
            int64 protocolFlow,
            bool hasProtocolFlowEma,
            uint64 protocolFlowEmaBlock,
            int128 protocolFlowEma
        );

    function getEmissionGateConfig()
        external
        view
        returns (
            uint64 blockEmission,
            int128 movingAlpha,
            bool netTaoFlowEnabled,
            int128 taoFlowCutoff,
            uint128 flowNormExponent,
            uint128 emissionBarQuantile,
            uint128 emissionGateExponent,
            uint128 emissionGateBar,
            uint64 flowEmaSmoothingFactor
        );

    function getSwapState(
        uint16 netuid
    )
        external
        view
        returns (
            uint16 feeRate,
            bool initialized,
            uint64 quoteWeight,
            uint64 taoReservoir,
            uint64 alphaReservoir
        );

    function hasSwapMigrationRun(bytes memory network) external view returns (bool);
}
