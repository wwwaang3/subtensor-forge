#!/usr/bin/env node
import readline from "node:readline";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { PRECOMPILES } from "./registry.mjs";
import { auditSoliditySource, auditPath } from "./auditor.mjs";
import { inspectSubnet, simSwapCurve, resolveRpc } from "./rpc.mjs";

const TOOLS = [
  {
    name: "subtensor_inspect_subnet",
    description: "Inspect live Bittensor Subtensor EVM precompile state (0x0802 IMetagraph, 0x0803 ISubnet, 0x0808 IAlpha) and dTAO swap slippage curve for a subnet.",
    inputSchema: {
      type: "object",
      properties: {
        network: { type: "string", enum: ["finney", "testnet"], default: "finney" },
        netuid: { type: "integer", minimum: 0, maximum: 65535, default: 1 },
      },
    },
  },
  {
    name: "subtensor_sim_swap",
    description: "Simulate dTAO TAO->Alpha swaps across TAO order sizes via AlphaPrecompile (0x0808).",
    inputSchema: {
      type: "object",
      properties: {
        network: { type: "string", enum: ["finney", "testnet"], default: "finney" },
        netuid: { type: "integer", default: 1 },
        taoSizes: { type: "array", items: { type: "number" }, default: [1, 10, 50, 100] },
      },
      required: ["netuid"],
    },
  },
  {
    name: "subtensor_audit_solidity",
    description: "Run SubtensorForge's 8-rule static Solidity security audit (9-dec rao vs 18-dec wei scaling, deprecated precompiles, moveStakeLimit value guard, subnet dissolution guard).",
    inputSchema: {
      type: "object",
      properties: {
        source: { type: "string", description: "Inline Solidity source string to audit." },
        path: { type: "string", description: "Workspace file or directory path to audit." },
      },
    },
  },
  {
    name: "subtensor_precompile_registry",
    description: "Return canonical Bittensor Subtensor EVM precompile registry (0x0400..0x0403 and 0x0800..0x0814).",
    inputSchema: {
      type: "object",
      properties: {
        category: { type: "string", enum: ["all", "Subtensor", "Crypto"], default: "all" },
      },
    },
  },
  {
    name: "subtensor_convert_units",
    description: "Convert cleanly between TAO, 9-decimal Bittensor rao, and 18-decimal EVM wei with dust/u64 checks.",
    inputSchema: {
      type: "object",
      properties: {
        wei: { type: "string", description: "Integer EVM wei string" },
        rao: { type: "string", description: "Integer Bittensor rao string" },
        tao: { type: "string", description: "Decimal TAO string" },
      },
    },
  },
];

export function convertUnits({ wei, rao, tao }) {
  const U64_MAX = 18446744073709551615n;
  if (wei !== undefined) {
    const w = BigInt(wei);
    const r = w / 1000000000n;
    const dust = w % 1000000000n;
    return {
      input: { wei: w.toString() },
      rao: r.toString(),
      taoApprox: (Number(r) / 1e9).toString(),
      dustWei: dust.toString(),
      exactRaoSafe: dust === 0n && r <= U64_MAX && r > 0n,
      fitsUint64Rao: r <= U64_MAX,
    };
  }
  if (rao !== undefined) {
    const r = BigInt(rao);
    const w = r * 1000000000n;
    return {
      input: { rao: r.toString() },
      wei: w.toString(),
      taoApprox: (Number(r) / 1e9).toString(),
      fitsUint64Rao: r >= 0n && r <= U64_MAX,
    };
  }
  if (tao !== undefined) {
    const [whole = "0", frac = ""] = String(tao).split(".");
    const padded = (frac + "000000000").slice(0, 9);
    const r = BigInt(whole) * 1000000000n + BigInt(padded);
    return {
      input: { tao: String(tao) },
      rao: r.toString(),
      wei: (r * 1000000000n).toString(),
      fitsUint64Rao: r >= 0n && r <= U64_MAX,
    };
  }
  throw new Error("Provide one of `wei`, `rao`, or `tao`.");
}

async function handleToolCall(name, args = {}) {
  if (name === "subtensor_precompile_registry") {
    const cat = args.category || "all";
    const items = cat === "all" ? PRECOMPILES : PRECOMPILES.filter((p) => p.category === cat);
    return { count: items.length, precompiles: items };
  }
  if (name === "subtensor_convert_units") {
    return convertUnits(args);
  }
  if (name === "subtensor_audit_solidity") {
    if (args.source) {
      const findings = auditSoliditySource(args.source, args.filename || "<inline>");
      return { filesScanned: 1, totalFindings: findings.length, findings };
    }
    if (args.path) return auditPath(args.path);
    throw new Error("Provide either `source` or `path`.");
  }
  if (name === "subtensor_inspect_subnet") {
    return await inspectSubnet(args.network || "finney", Number(args.netuid ?? 1));
  }
  if (name === "subtensor_sim_swap") {
    const net = resolveRpc(args.network || "finney");
    return await simSwapCurve(net.rpcUrl, Number(args.netuid ?? 1), args.taoSizes || [1, 10, 50, 100]);
  }
  throw new Error(`Unknown tool: ${name}`);
}

export async function handleRpcMessage(msg) {
  const { id, method, params } = msg;
  if (method === "notifications/initialized" || id === undefined) return null;
  if (method === "initialize") {
    return {
      jsonrpc: "2.0",
      id,
      result: {
        protocolVersion: "2024-11-05",
        serverInfo: { name: "subtensor-forge-mcp", version: "0.1.0" },
        capabilities: { tools: {} },
      },
    };
  }
  if (method === "tools/list") {
    return { jsonrpc: "2.0", id, result: { tools: TOOLS } };
  }
  if (method === "tools/call") {
    try {
      const data = await handleToolCall(params?.name, params?.arguments || {});
      return {
        jsonrpc: "2.0",
        id,
        result: { content: [{ type: "text", text: JSON.stringify(data, null, 2) }] },
      };
    } catch (err) {
      return {
        jsonrpc: "2.0",
        id,
        result: { isError: true, content: [{ type: "text", text: err.message || String(err) }] },
      };
    }
  }
  return {
    jsonrpc: "2.0",
    id,
    error: { code: -32601, message: `Method not found: ${method}` },
  };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])) {
  const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
  rl.on("line", async (line) => {
    const trimmed = line.trim();
    if (!trimmed) return;
    let msg;
    try {
      msg = JSON.parse(trimmed);
    } catch (err) {
      process.stdout.write(JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32700, message: err.message } }) + "\n");
      return;
    }
    const resp = await handleRpcMessage(msg);
    if (resp) process.stdout.write(JSON.stringify(resp) + "\n");
  });
}
