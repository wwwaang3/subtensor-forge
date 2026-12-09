// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title TaoUnits
/// @notice Unit conversion and slippage safety math bridging 18-decimal EVM wei and 9-decimal Bittensor rao/alpha.
library TaoUnits {
    uint256 internal constant RAO_PER_TAO = 1e9;
    uint256 internal constant WEI_PER_RAO = 1e9;
    uint256 internal constant WEI_PER_TAO = 1e18;
    uint256 internal constant BPS_DENOMINATOR = 10_000;

    error SubRaoDust(uint256 weiAmount, uint256 dustWei);
    error RaoOverflow(uint256 raoAmount);
    error InvalidSlippageBps(uint16 slippageBps);
    error ZeroAmount();

    /// @notice Converts an EVM wei amount into exact Bittensor rao (`uint64`). Reverts on sub-rao dust (`% 1e9 != 0`) or uint64 overflow.
    function weiToRaoExact(uint256 weiAmount) internal pure returns (uint64) {
        if (weiAmount == 0) revert ZeroAmount();
        uint256 dust = weiAmount % WEI_PER_RAO;
        if (dust != 0) revert SubRaoDust(weiAmount, dust);
        uint256 rao = weiAmount / WEI_PER_RAO;
        if (rao > type(uint64).max) revert RaoOverflow(rao);
        return uint64(rao);
    }

    /// @notice Converts an EVM wei amount into floored Bittensor rao (`uint64`) and unconvertible wei remainder.
    function weiToRaoFloor(uint256 weiAmount) internal pure returns (uint64 rao, uint256 dustWei) {
        uint256 raoWide = weiAmount / WEI_PER_RAO;
        if (raoWide > type(uint64).max) revert RaoOverflow(raoWide);
        rao = uint64(raoWide);
        dustWei = weiAmount % WEI_PER_RAO;
    }

    /// @notice Converts 9-decimal rao or alpha into 18-decimal EVM wei.
    function raoToWei(uint64 raoAmount) internal pure returns (uint256) {
        return uint256(raoAmount) * WEI_PER_RAO;
    }

    /// @notice Computes minimum acceptable output after applying `slippageBps` tolerance.
    function minOutWithSlippageBps(uint256 expectedOut, uint16 slippageBps) internal pure returns (uint256) {
        if (slippageBps >= BPS_DENOMINATOR) revert InvalidSlippageBps(slippageBps);
        return (expectedOut * (BPS_DENOMINATOR - slippageBps)) / BPS_DENOMINATOR;
    }

    /// @notice Computes ceiling limit price in rao per alpha given spot/expected price and tolerance bps.
    function maxLimitPriceRaoPerAlpha(uint256 spotPriceRao, uint16 slippageBps) internal pure returns (uint256) {
        if (slippageBps >= BPS_DENOMINATOR) revert InvalidSlippageBps(slippageBps);
        return (spotPriceRao * (BPS_DENOMINATOR + slippageBps) + BPS_DENOMINATOR - 1) / BPS_DENOMINATOR;
    }

    /// @notice Computes positive execution price impact in basis points (`0` if favorable).
    function priceImpactBps(uint256 referencePrice, uint256 effectivePrice) internal pure returns (uint256) {
        if (referencePrice == 0 || effectivePrice <= referencePrice) return 0;
        return ((effectivePrice - referencePrice) * BPS_DENOMINATOR) / referencePrice;
    }
}
