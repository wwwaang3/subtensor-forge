# SubtensorForge — Technical & Go-To-Market Pitch

## Problem
Smart contract developers building DeFi vaults, liquid staking wrappers, and cross-subnet treasuries on **Bittensor Subtensor EVM** (`chainId 964` Finney, `chainId 945` Testnet) face three major adoption blockers:
1. **Broken Foundry `--fork-url` DX**: Standard Foundry forks against `lite.chain.opentensor.ai` lack Subtensor's Substrate/Frontier native Rust precompile runtime bytecode (`0x0800..0x0814`), so integration tests revert locally unless teams hand-roll ad-hoc mocks.
2. **Catastrophic Unit Scaling Bugs (`1e9` rao vs `1e18` wei)**: `StakingV2` (`0x0805`) and `AlphaPrecompile` (`0x0808`) use 9-decimal `rao/alpha` inside Solidity `payable` calls whose `msg.value` arrives in 18-decimal `wei` — creating a `10^9x` footgun alongside non-payable `moveStakeLimit` (`uint16`/`uint64` ABI widths) and deprecated `0x0801`/`0x0807` precompiles.
3. **Fragmented AI Agent Tooling**: Coding agents lack an authoritative, selector-verified bridge to inspect live subnet `dTAO` liquidity, simulate slippage curves, and lint Solidity code for Subtensor-specific hazards.

## Solution (`SubtensorForge`)
- **Snapshot -> `vm.etch` Hydration Harness**: 1 CLI command snapshots live Finney `0x0802/0x0803/0x0808` state directly into Foundry Solidity (`FinneyHydratedState.sol`), turning failing `--fork-url` runs into faithful deterministic Foundry tests (`21/21` offline + hydrated tests, plus `1/1` live Finney fork probe).
- **`TaoUnits` + `SafeAlphaVault`**: Reference Solidity library eliminating sub-rao dust, `uint64` overflow, unbounded slippage, dissolving-subnet stakes, and disabled-precompile calls.
- **8-Rule `Rao/Wei` CI Auditor (`SF-001..SF-008`) & Zero-Dep MCP Server**: Runs standalone, inside GitHub Actions CI, inside any MCP-compatible IDE, and directly in a browser-based workbench (`https://wwwaang3.github.io/subtensor-forge/`).

## Go-To-Market & Ecosystem Fit
- Zero npm/submodule friction: drop `SubtensorForge` into any Foundry Bittensor EVM project or add the GitHub Action CI gate in 30 seconds.
- Targets every EVM team deploying on Subtensor Finney (`StakingV2` LSTs, automated subnet allocators, EVM-to-SS58 identity dApps via `IUidLookup`, and `dTAO` routers).
