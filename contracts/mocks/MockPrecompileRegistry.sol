// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/IPrecompileRegistry.sol";
import "../interfaces/SubtensorAddresses.sol";

/// @title MockPrecompileRegistry
/// @notice Faithful local Foundry test double for Subtensor PrecompileRegistry (`0x...0813`).
contract MockPrecompileRegistry {
    mapping(address => IPrecompileRegistry.PrecompileStatus) internal statuses;

    constructor() {
        _seedDefaults();
    }

    function seedDefaults() external {
        _seedDefaults();
    }

    function _seedDefaults() internal {
        statuses[SubtensorAddresses.STAKING_V1] = IPrecompileRegistry.PrecompileStatus({
            isDeprecated: true,
            isDisabled: false,
            newPrecompile: SubtensorAddresses.STAKING_V2,
            newSelector: bytes4(0),
            message: "Migrate to StakingPrecompileV2 (0x0805)"
        });
        statuses[SubtensorAddresses.STORAGE_QUERY] = IPrecompileRegistry.PrecompileStatus({
            isDeprecated: true,
            isDisabled: false,
            newPrecompile: address(0),
            newSelector: bytes4(0),
            message: "Deprecation planned: use typed runtime view precompiles"
        });
    }

    function setPrecompileStatus(
        address precompile,
        bool isDeprecated,
        bool isDisabled,
        address newPrecompile,
        bytes4 newSelector,
        string calldata message
    ) external {
        statuses[precompile] = IPrecompileRegistry.PrecompileStatus({
            isDeprecated: isDeprecated,
            isDisabled: isDisabled,
            newPrecompile: newPrecompile,
            newSelector: newSelector,
            message: message
        });
    }

    function getPrecompileStatus(
        address precompile,
        bytes4 selector
    ) external view returns (IPrecompileRegistry.PrecompileStatus memory) {
        selector;
        return statuses[precompile];
    }
}
