// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title MockSubnetPrecompile
/// @notice Faithful local Foundry test double for Subtensor SubnetPrecompile (`0x...0803`).
contract MockSubnetPrecompile {
    struct SubnetCfg {
        uint16 kappa;
        uint16 immunityPeriod;
        bool yuma3Enabled;
        bool commitRevealEnabled;
        bool dissolving;
        bool cleanupInProgress;
        uint8 cleanupPhase;
        uint64 minBurn;
        uint64 maxBurn;
        uint64 regCounter;
        bool regAllowed;
    }

    mapping(uint16 => SubnetCfg) public configs;

    function setSubnetConfig(
        uint16 netuid,
        uint16 kappa,
        uint16 immunityPeriod,
        bool yuma3Enabled,
        bool commitRevealEnabled,
        uint64 minBurn,
        uint64 maxBurn
    ) external {
        SubnetCfg storage c = configs[netuid];
        c.kappa = kappa;
        c.immunityPeriod = immunityPeriod;
        c.yuma3Enabled = yuma3Enabled;
        c.commitRevealEnabled = commitRevealEnabled;
        c.minBurn = minBurn;
        c.maxBurn = maxBurn;
        c.regAllowed = true;
        if (c.regCounter == 0) c.regCounter = 1;
    }

    function setDissolutionStatus(uint16 netuid, bool dissolving, bool cleanupInProgress, uint8 phase) external {
        SubnetCfg storage c = configs[netuid];
        c.dissolving = dissolving;
        c.cleanupInProgress = cleanupInProgress;
        c.cleanupPhase = phase;
    }

    function getKappa(uint16 netuid) external view returns (uint16) {
        return configs[netuid].kappa;
    }

    function getImmunityPeriod(uint16 netuid) external view returns (uint16) {
        return configs[netuid].immunityPeriod;
    }

    function getYuma3Enabled(uint16 netuid) external view returns (bool) {
        return configs[netuid].yuma3Enabled;
    }

    function getCommitRevealWeightsEnabled(uint16 netuid) external view returns (bool) {
        return configs[netuid].commitRevealEnabled;
    }

    function isSubnetDissolving(uint16 netuid) external view returns (bool) {
        return configs[netuid].dissolving;
    }

    function getSubnetDissolutionStatus(
        uint16 netuid
    ) external view returns (bool isDissolving, bool cleanupInProgress, uint8 cleanupPhase) {
        SubnetCfg storage c = configs[netuid];
        return (c.dissolving, c.cleanupInProgress, c.cleanupPhase);
    }

    function getMinBurn(uint16 netuid) external view returns (uint64) {
        return configs[netuid].minBurn;
    }

    function getMaxBurn(uint16 netuid) external view returns (uint64) {
        return configs[netuid].maxBurn;
    }

    function getRegisteredSubnetCounter(uint16 netuid) external view returns (uint64) {
        return configs[netuid].regCounter;
    }

    function getNetworkRegistrationAllowed(uint16 netuid) external view returns (bool) {
        return configs[netuid].regAllowed;
    }
}
