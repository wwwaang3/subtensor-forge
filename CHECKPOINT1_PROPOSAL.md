# Checkpoint #1 Proposal — SubtensorForge (Track 2: Developer Tools & Infrastructure)

- **Project**: `SubtensorForge`
- **Track**: Developer Tools & Infrastructure (`2026 Bittensor Global Hackathon`)
- **Core Thesis**: Eliminate the Foundry `--fork-url` native precompile blindspot (`0x0800..0x0814`) and `18-decimal wei` vs `9-decimal rao` smart contract vulnerabilities on Subtensor EVM (`Finney 964` / `Testnet 945`).
- **Milestones**:
  - **M1 (Proposal + Architecture)**: Canonical Solidity interface bundle (`0x0400..0x0403`, `0x0800..0x0814`), `TaoUnits` safe scaling math, `MockAlpha`/`MockMetagraph`/`MockSubnet`/`MockStakingV2`/`MockUidLookup`/`MockPrecompileRegistry`.
  - **M2 (Live Fork Hydration + Static Auditor)**: Batched JSON-RPC CLI generating `FinneyHydratedState.sol`, 8-rule `Rao/Wei` Solidity CI auditor (`SF-001..SF-008`), stdio MCP server, and live `Finney`/`Testnet` parity suite.
  - **M3 (Interactive Workbench + Launch)**: Hosted GitHub Pages live explorer (`docs/index.html`) with live Finney RPC swap slippage visualizer, browser auditor, GitHub Actions CI, and narrated walkthrough demo.
