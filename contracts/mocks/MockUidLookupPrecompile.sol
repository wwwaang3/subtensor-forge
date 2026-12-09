// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../interfaces/IUidLookup.sol";

/// @title MockUidLookupPrecompile
/// @notice Faithful local Foundry test double for Subtensor UidLookupPrecompile (`0x...0806`).
contract MockUidLookupPrecompile {
    mapping(uint16 => mapping(address => LookupItem[])) internal reverseMap;
    mapping(uint16 => mapping(uint16 => address)) internal forwardAddress;
    mapping(uint16 => mapping(uint16 => uint64)) internal forwardBlock;
    mapping(uint16 => mapping(uint16 => bool)) internal forwardExists;

    function setAssociation(uint16 netuid, uint16 uid, address evmAddr, uint64 blockAssociated) external {
        forwardAddress[netuid][uid] = evmAddr;
        forwardBlock[netuid][uid] = blockAssociated;
        forwardExists[netuid][uid] = true;
        reverseMap[netuid][evmAddr].push(LookupItem({uid: uid, block_associated: blockAssociated}));
    }

    function uidLookup(
        uint16 netuid,
        address evm_address,
        uint16 limit
    ) external view returns (LookupItem[] memory) {
        LookupItem[] storage stored = reverseMap[netuid][evm_address];
        uint256 n = stored.length;
        if (limit < n) n = limit;
        LookupItem[] memory out = new LookupItem[](n);
        for (uint256 i = 0; i < n; i++) {
            out[i] = stored[i];
        }
        return out;
    }

    function getAssociatedEvmAddress(
        uint16 netuid,
        uint16 uid
    ) external view returns (bool exists, address evmAddress, uint64 blockAssociated) {
        return (forwardExists[netuid][uid], forwardAddress[netuid][uid], forwardBlock[netuid][uid]);
    }
}
