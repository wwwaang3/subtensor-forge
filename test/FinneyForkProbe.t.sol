// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./TestBase.sol";
import "../contracts/interfaces/SubtensorAddresses.sol";

/// @title FinneyForkProbeTest
/// @notice Zero-storage-slot live Finney fork probe (`--fork-url`) proving raw REVM lacks Subtensor Rust precompiles (`0` eth_getStorageAt calls).
contract FinneyForkProbeTest is TestBase {
    function testFork_ProvesRawRevmLacksSubtensorPrecompiles() public view {
        assertEq(block.chainid, SubtensorAddresses.FINNEY_CHAIN_ID, "Must execute against Finney fork chainId 964");
        assertGt(block.number, 9_000_000, "Must point to live Finney block height");
        assertEq(SubtensorAddresses.METAGRAPH.code.length, 0, "Raw REVM lacks Rust runtime precompile bytecode at 0x0802");
        assertEq(SubtensorAddresses.ALPHA.code.length, 0, "Raw REVM lacks Rust runtime precompile bytecode at 0x0808");
    }
}
