// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

address constant IUID_LOOKUP_ADDRESS = 0x0000000000000000000000000000000000000806;

struct LookupItem {
    uint16 uid;
    uint64 block_associated;
}

/// @title IUidLookup
/// @notice Canonical Subtensor UidLookupPrecompile interface (`0x...0806`).
interface IUidLookup {
    function uidLookup(
        uint16 netuid,
        address evm_address,
        uint16 limit
    ) external view returns (LookupItem[] memory);

    function getAssociatedEvmAddress(
        uint16 netuid,
        uint16 uid
    ) external view returns (bool exists, address evmAddress, uint64 blockAssociated);
}
