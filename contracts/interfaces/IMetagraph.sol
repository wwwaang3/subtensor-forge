// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

address constant IMETAGRAPH_ADDRESS = 0x0000000000000000000000000000000000000802;

struct AxonInfo {
    uint64 block;
    uint32 version;
    uint128 ip;
    uint16 port;
    uint8 ip_type;
    uint8 protocol;
}

/// @title IMetagraph
/// @notice Canonical Subtensor MetagraphPrecompile interface (`0x...0802`).
interface IMetagraph {
    function getUidCount(uint16 netuid) external view returns (uint16);
    function getStake(uint16 netuid, uint16 uid) external view returns (uint64);
    function getRank(uint16 netuid, uint16 uid) external view returns (uint16);
    function getTrust(uint16 netuid, uint16 uid) external view returns (uint16);
    function getConsensus(uint16 netuid, uint16 uid) external view returns (uint16);
    function getIncentive(uint16 netuid, uint16 uid) external view returns (uint16);
    function getDividends(uint16 netuid, uint16 uid) external view returns (uint16);
    function getEmission(uint16 netuid, uint16 uid) external view returns (uint64);
    function getVtrust(uint16 netuid, uint16 uid) external view returns (uint16);
    function getValidatorStatus(uint16 netuid, uint16 uid) external view returns (bool);
    function getLastUpdate(uint16 netuid, uint16 uid) external view returns (uint64);
    function getIsActive(uint16 netuid, uint16 uid) external view returns (bool);
    function getAxon(uint16 netuid, uint16 uid) external view returns (AxonInfo memory);
    function getHotkey(uint16 netuid, uint16 uid) external view returns (bytes32);
    function getColdkey(uint16 netuid, uint16 uid) external view returns (bytes32);
}
