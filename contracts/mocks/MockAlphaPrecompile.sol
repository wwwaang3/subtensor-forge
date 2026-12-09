// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/IAlpha.sol";

/// @title MockAlphaPrecompile
/// @notice Faithful local Foundry test double for Subtensor AlphaPrecompile (`0x...0808`).
contract MockAlphaPrecompile {
    struct PoolState {
        uint64 taoInPool;
        uint64 alphaInPool;
        uint64 alphaOutPool;
        uint64 alphaIssuance;
        uint256 movingAlphaPrice;
        uint16 mechanism;
        uint16 feeRateBps; // denominator 10_000 (default 5 bps = 0.05%)
        bool initialized;
        bool emissionEnabled;
    }

    uint256 internal constant PRICE_SCALE = 1e9;
    uint16 internal constant ROOT_NETUID = 0;

    mapping(uint16 => PoolState) public pools;
    uint256 public taoWeight = 180_000_000; // 0.18 * 1e9 default weight scale
    uint256 public sumAlphaPrice;
    uint256 public ckBurn = 180;

    function setPool(
        uint16 netuid,
        uint64 taoInPool,
        uint64 alphaInPool,
        uint64 alphaOutPool,
        uint16 mechanism
    ) external {
        PoolState storage p = pools[netuid];
        uint256 oldSpot = getAlphaPrice(netuid);
        p.taoInPool = taoInPool;
        p.alphaInPool = alphaInPool;
        p.alphaOutPool = alphaOutPool;
        p.alphaIssuance = alphaInPool + alphaOutPool;
        p.mechanism = mechanism;
        if (p.feeRateBps == 0) p.feeRateBps = 5;
        p.initialized = true;
        p.emissionEnabled = true;
        uint256 newSpot = _computeSpot(taoInPool, alphaInPool);
        if (p.movingAlphaPrice == 0) p.movingAlphaPrice = newSpot;
        sumAlphaPrice = sumAlphaPrice >= oldSpot ? (sumAlphaPrice - oldSpot + newSpot) : newSpot;
    }

    function setSwapFeeRate(uint16 netuid, uint16 feeRateBps) external {
        pools[netuid].feeRateBps = feeRateBps;
    }

    function setMovingAlphaPrice(uint16 netuid, uint256 movingPrice) external {
        pools[netuid].movingAlphaPrice = movingPrice;
    }

    function _computeSpot(uint64 taoIn, uint64 alphaIn) internal pure returns (uint256) {
        if (alphaIn == 0) return PRICE_SCALE;
        return (uint256(taoIn) * PRICE_SCALE) / uint256(alphaIn);
    }

    function getAlphaPrice(uint16 netuid) public view returns (uint256) {
        PoolState storage p = pools[netuid];
        if (!p.initialized || p.mechanism == 0) return PRICE_SCALE;
        return _computeSpot(p.taoInPool, p.alphaInPool);
    }

    function getMovingAlphaPrice(uint16 netuid) external view returns (uint256) {
        PoolState storage p = pools[netuid];
        return p.movingAlphaPrice == 0 ? getAlphaPrice(netuid) : p.movingAlphaPrice;
    }

    function getTaoInPool(uint16 netuid) external view returns (uint64) {
        return pools[netuid].taoInPool;
    }

    function getAlphaInPool(uint16 netuid) external view returns (uint64) {
        return pools[netuid].alphaInPool;
    }

    function getAlphaOutPool(uint16 netuid) external view returns (uint64) {
        return pools[netuid].alphaOutPool;
    }

    function getAlphaIssuance(uint16 netuid) external view returns (uint64) {
        return pools[netuid].alphaIssuance;
    }

    function getTaoWeight() external view returns (uint256) {
        return taoWeight;
    }

    function getSubnetMechanism(uint16 netuid) external view returns (uint16) {
        return pools[netuid].mechanism;
    }

    function getRootNetuid() external pure returns (uint16) {
        return ROOT_NETUID;
    }

    function getSumAlphaPrice() external view returns (uint256) {
        return sumAlphaPrice;
    }

    function getCKBurn() external view returns (uint256) {
        return ckBurn;
    }

    function simSwapTaoForAlpha(uint16 netuid, uint64 tao) external view returns (uint256) {
        if (tao == 0) return 0;
        PoolState storage p = pools[netuid];
        if (!p.initialized || p.taoInPool == 0 || p.alphaInPool == 0) return 0;
        if (p.mechanism == 0) return tao;
        uint256 taoAfterFee = (uint256(tao) * (10_000 - p.feeRateBps)) / 10_000;
        uint256 k = uint256(p.taoInPool) * uint256(p.alphaInPool);
        uint256 newTao = uint256(p.taoInPool) + taoAfterFee;
        uint256 newAlpha = k / newTao;
        return uint256(p.alphaInPool) - newAlpha;
    }

    function simSwapAlphaForTao(uint16 netuid, uint64 alpha) external view returns (uint256) {
        if (alpha == 0) return 0;
        PoolState storage p = pools[netuid];
        if (!p.initialized || p.taoInPool == 0 || p.alphaInPool == 0) return 0;
        if (p.mechanism == 0) return alpha;
        uint256 alphaAfterFee = (uint256(alpha) * (10_000 - p.feeRateBps)) / 10_000;
        uint256 k = uint256(p.taoInPool) * uint256(p.alphaInPool);
        uint256 newAlpha = uint256(p.alphaInPool) + alphaAfterFee;
        uint256 newTao = k / newAlpha;
        return uint256(p.taoInPool) - newTao;
    }

    function getSwapState(
        uint16 netuid
    )
        external
        view
        returns (uint16 feeRate, bool initialized, uint64 quoteWeight, uint64 taoReservoir, uint64 alphaReservoir)
    {
        PoolState storage p = pools[netuid];
        return (p.feeRateBps, p.initialized, 1e9, p.taoInPool, p.alphaInPool);
    }

    function getSubnetEconomicState(
        uint16 netuid
    )
        external
        view
        returns (bool emissionEnabled, uint128 rootProportion, uint64 excessTao, uint64 rootSellTao, uint64 protocolAlpha)
    {
        PoolState storage p = pools[netuid];
        return (p.emissionEnabled, 0, 0, 0, 0);
    }
}
