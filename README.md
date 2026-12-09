# SubtensorForge

**Bittensor Subtensor EVM Precompile DevKit (`0x0800..0x0814`), Fork-Hydrated Foundry Harness, `Rao/Wei` Static Security Auditor, Zero-Dependency CLI + MCP Server & Live Workbench.**

- **Target Track**: 2026 Bittensor Global Hackathon — **Developer Tools & Infrastructure**
- **Live Interactive Workbench (GitHub Pages)**: https://wwwaang3.github.io/subtensor-forge/
- **Repository**: https://github.com/wwwaang3/subtensor-forge

---

## Why Bittensor EVM Builders Hit a Wall Without SubtensorForge

When teams build Solidity contracts on **Bittensor Subtensor EVM** (`Finney Chain ID 964`, `Testnet Chain ID 945`), two hidden failure modes break almost every workflow:

1. **Raw `forge test --fork-url` REVM Blindspot**: Running Foundry against `https://lite.chain.opentensor.ai` successfully connects to Finney block height & `chainId 964`, **but local REVM contains zero bytecode at `0x0800..0x0814`** because Subtensor precompiles execute inside Substrate/Frontier native Rust handlers. Calling `IMetagraph(0x0802)` or `IAlpha(0x0808)` directly inside a standard fork reverts with `EvmError: Revert`.
2. **18-Decimal EVM `wei` vs 9-Decimal Bittensor `rao/alpha` Drift**: `StakingPrecompileV2` (`0x0805`) and `AlphaPrecompile` (`0x0808`) interpret amounts in **9-decimal `rao` (`1 TAO = 1e9 rao`)**, not 18-decimal EVM `wei` (`1e18`). Passing raw `msg.value` or `1 ether` into `addStakeLimit` over-scales stake requests by `1,000,000,000x` (`1e9x`), while `moveStakeLimit` is strictly non-payable and rejects `{value: ...}`.

**SubtensorForge** solves both in one zero-dependency developer stack:

- **1. Snapshot -> Hydrate Foundry Test Harness (`SubtensorPrecompileHarness` + `FinneyHydratedState`)**: Fetches live Finney state via batched JSON-RPC `eth_call`s into `docs/finney-snapshot.json` and `contracts/mocks/FinneyHydratedState.sol`, then mounts faithful constant-product `dTAO`, `Metagraph`, `Subnet`, `StakingV2`, `UidLookup`, and `PrecompileRegistry` test doubles onto `0x0802..0x0813` via `vm.etch`.
- **2. Safe Math & Reference Vault (`TaoUnits.sol` + `SafeAlphaVault.sol`)**: Exact `weiToRaoExact` (reverts on sub-rao dust `% 1e9 != 0` and `uint64` overflow), dissolution checks (`ISubnet.isSubnetDissolving`), active validator + `vtrust` verification, AMM swap simulation (`simSwapTaoForAlpha`), and precompile registry gate (`IPrecompileRegistry`).
- **3. 8-Rule Static Solidity Auditor (`SF-001..SF-008`)**: CLI & CI gate detecting deprecated `StakingV1` (`0x0801`), deprecated `StorageQuery` (`0x0807`), raw `msg.value` passed into rao args, `ether`/`1e18` literals in rao calls, unbounded `addStake`/`removeStake`, payable `moveStakeLimit`, missing dissolution checks, and unchecked low-level precompile `.call`s.
- **4. Zero-Dependency CLI & Stdio MCP Server**: Inspect live Finney (`964`) / Testnet (`945`) subnets, simulate `1..100 TAO` `dTAO` slippage curves, verify all 21 runtime precompiles via `IPrecompileRegistry (0x0813)`, convert units, and expose 5 MCP tools (`subtensor_inspect_subnet`, `subtensor_sim_swap`, `subtensor_audit_solidity`, `subtensor_precompile_registry`, `subtensor_convert_units`) to AI coding assistants.
- **5. Browser Live Workbench (`docs/index.html`)**: Live `Finney 964 / Testnet 945` precompile explorer, interactive SVG slippage curve, live Solidity auditor, and 25-precompile registry.

---

## Quick Start

```bash
# 1. Inspect live Finney SN1 (IMetagraph + ISubnet + IAlpha + 1..100 TAO slippage)
node cli/subtensor-forge.mjs inspect --net finney --netuid 1

# 2. Refresh live Finney snapshot & Solidity FinneyHydratedState fixture (default: SN1,8,19,64)
node cli/subtensor-forge.mjs snapshot --net finney --netuids 1,8,19,64 \
  --out docs/finney-snapshot.json --sol contracts/mocks/FinneyHydratedState.sol

# 3. Audit Solidity contracts for Rao/Wei & precompile bugs (exits non-zero on High/Critical)
node cli/subtensor-forge.mjs audit contracts/examples/SafeAlphaVault.sol
node cli/subtensor-forge.mjs audit contracts/examples/VulnerableStakerFixture.sol

# 4. Run offline Foundry unit + fuzz + hydrated Finney parity suite (21/21 tests)
forge test --no-match-path test/FinneyForkProbe.t.sol -vv

# 5. Run live Finney Fork precompile-absence probe (Chain ID 964, 1/1 test)
forge test --match-path test/FinneyForkProbe.t.sol --fork-url https://lite.chain.opentensor.ai -vv

# 6. Run Node CLI, auditor & MCP server test suites (+ live Finney/Testnet parity)
node --test tests/cli.test.mjs
node --test tests/finney-parity.test.mjs

# 7. Launch stdio MCP server for Claude Code / Cursor / Codex / Antigravity
node cli/mcp-server.mjs
```

---

## Live Verified Finney Snapshot Reference (Block `9684104`, Chain ID `964`)

| Subnet | Spot `alphaPrice` (~TAO/α) | `taoInPool` (TAO) | `alphaInPool` (α) | `1 TAO` Swap Quote | `100 TAO` Slippage | `kappa` / `immunity` / `UIDs` |
|---:|---:|---:|---:|---:|---:|---|
| **SN1** | `0.00512725` | `20,395.69` | `3,977,900.13` | `194.9285 α` | `0.5407%` | `32767 / 7200 / 256` |
| **SN8** | `0.03657320` | `93,672.83` | `2,561,242.20` | `27.3284 α` | `0.1571%` | `32767 / 1200 / 256` |
| **SN19** | `0.00751719` | `28,508.24` | `3,792,404.26` | `132.9567 α` | `0.4012%` | `32767 / 21600 / 256` |
| **SN64** | `0.05734261` | `187,077.77` | `3,262,456.61` | `17.4302 α` | `0.1038%` | `32767 / 5000 / 256` |

*(Refresh live at any moment via `node cli/subtensor-forge.mjs snapshot` or the live browser workbench.)*

---

## MCP Configuration

```json
{
  "mcpServers": {
    "subtensor-forge": {
      "command": "node",
      "args": ["/path/to/subtensor-forge/cli/mcp-server.mjs"]
    }
  }
}
```
