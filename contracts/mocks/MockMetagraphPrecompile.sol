// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/IMetagraph.sol";

/// @title MockMetagraphPrecompile
/// @notice Faithful local Foundry test double for Subtensor MetagraphPrecompile (`0x...0802`).
contract MockMetagraphPrecompile {
    struct NeuronState {
        uint64 stake;
        uint16 rank;
        uint16 trust;
        uint16 consensus;
        uint16 incentive;
        uint16 dividends;
        uint64 emission;
        uint16 vtrust;
        bool isValidator;
        uint64 lastUpdate;
        bool isActive;
        bytes32 hotkey;
        bytes32 coldkey;
        AxonInfo axon;
    }

    mapping(uint16 => uint16) public uidCounts;
    mapping(uint16 => mapping(uint16 => NeuronState)) internal neurons;

    function setUidCount(uint16 netuid, uint16 count) external {
        uidCounts[netuid] = count;
    }

    function setNeuron(
        uint16 netuid,
        uint16 uid,
        bytes32 hotkey,
        bytes32 coldkey,
        uint64 stake,
        bool isValidator,
        uint16 vtrust,
        bool isActive
    ) external {
        if (uid >= uidCounts[netuid]) {
            uidCounts[netuid] = uid + 1;
        }
        NeuronState storage n = neurons[netuid][uid];
        n.hotkey = hotkey;
        n.coldkey = coldkey;
        n.stake = stake;
        n.isValidator = isValidator;
        n.vtrust = vtrust;
        n.isActive = isActive;
        n.lastUpdate = uint64(block.number);
    }

    function getUidCount(uint16 netuid) external view returns (uint16) {
        return uidCounts[netuid];
    }

    function getStake(uint16 netuid, uint16 uid) external view returns (uint64) {
        return neurons[netuid][uid].stake;
    }

    function getRank(uint16 netuid, uint16 uid) external view returns (uint16) {
        return neurons[netuid][uid].rank;
    }

    function getTrust(uint16 netuid, uint16 uid) external view returns (uint16) {
        return neurons[netuid][uid].trust;
    }

    function getConsensus(uint16 netuid, uint16 uid) external view returns (uint16) {
        return neurons[netuid][uid].consensus;
    }

    function getIncentive(uint16 netuid, uint16 uid) external view returns (uint16) {
        return neurons[netuid][uid].incentive;
    }

    function getDividends(uint16 netuid, uint16 uid) external view returns (uint16) {
        return neurons[netuid][uid].dividends;
    }

    function getEmission(uint16 netuid, uint16 uid) external view returns (uint64) {
        return neurons[netuid][uid].emission;
    }

    function getVtrust(uint16 netuid, uint16 uid) external view returns (uint16) {
        return neurons[netuid][uid].vtrust;
    }

    function getValidatorStatus(uint16 netuid, uint16 uid) external view returns (bool) {
        return neurons[netuid][uid].isValidator;
    }

    function getLastUpdate(uint16 netuid, uint16 uid) external view returns (uint64) {
        return neurons[netuid][uid].lastUpdate;
    }

    function getIsActive(uint16 netuid, uint16 uid) external view returns (bool) {
        return neurons[netuid][uid].isActive;
    }

    function getAxon(uint16 netuid, uint16 uid) external view returns (AxonInfo memory) {
        return neurons[netuid][uid].axon;
    }

    function getHotkey(uint16 netuid, uint16 uid) external view returns (bytes32) {
        return neurons[netuid][uid].hotkey;
    }

    function getColdkey(uint16 netuid, uint16 uid) external view returns (bytes32) {
        return neurons[netuid][uid].coldkey;
    }
}
