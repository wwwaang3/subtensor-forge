import { NETWORKS, PRECOMPILES } from "./registry.mjs";
import { encodeCall, decodeUint, decodeBool, decodeBytes32, decodeAddress, decodeUtf8String } from "./abi.mjs";
import { selector } from "./keccak.mjs";

const ADDR = {
  METAGRAPH: "0x0000000000000000000000000000000000000802",
  SUBNET: "0x0000000000000000000000000000000000000803",
  STAKING_V2: "0x0000000000000000000000000000000000000805",
  ALPHA: "0x0000000000000000000000000000000000000808",
  REGISTRY: "0x0000000000000000000000000000000000000813",
};

export function resolveRpc(netOrUrl = "finney") {
  if (/^https?:\/\//i.test(netOrUrl)) {
    return { name: "Custom RPC", rpcUrl: netOrUrl, altRpcUrl: null };
  }
  const net = NETWORKS[netOrUrl.toLowerCase()];
  if (!net) throw new Error(`Unknown network "${netOrUrl}". Use "finney", "testnet", or an https:// RPC URL.`);
  return net;
}

async function postJsonBatchOnce(rpcUrl, payload, timeoutMs) {
  const res = await fetch(rpcUrl, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(payload),
    signal: AbortSignal.timeout(timeoutMs),
  });
  if (!res.ok) throw new Error(`RPC HTTP ${res.status} on ${rpcUrl}`);
  return res.json();
}

export async function jsonRpcBatch(netOrUrl, requests, timeoutMs = 20000) {
  const net = resolveRpc(netOrUrl);
  const payload = requests.map((req, idx) => ({
    jsonrpc: "2.0",
    id: req.id ?? idx + 1,
    method: req.method,
    params: req.params || [],
  }));

  let raw;
  let usedUrl = net.rpcUrl;
  try {
    raw = await postJsonBatchOnce(net.rpcUrl, payload, timeoutMs);
  } catch (primaryErr) {
    if (!net.altRpcUrl) throw primaryErr;
    usedUrl = net.altRpcUrl;
    raw = await postJsonBatchOnce(net.altRpcUrl, payload, timeoutMs);
  }

  const arr = Array.isArray(raw) ? raw : [raw];
  const byId = new Map(arr.map((item) => [item.id, item]));
  const results = payload.map((req) => {
    const item = byId.get(req.id);
    if (!item) throw new Error(`Missing batch item id=${req.id} (${req.method}) from ${usedUrl}`);
    if (item.error) throw new Error(`RPC error (${req.method}): ${item.error.message || JSON.stringify(item.error)}`);
    return item.result;
  });
  return { rpcUrl: usedUrl, netName: net.name, results };
}

export async function simSwapCurve(netOrUrl, netuid, taoSizes = [1, 10, 50, 100]) {
  const reqs = [
    { method: "eth_call", params: [{ to: ADDR.ALPHA, data: encodeCall("getAlphaPrice(uint16)", [netuid]) }, "latest"] },
    ...taoSizes.map((tao) => ({
      method: "eth_call",
      params: [
        { to: ADDR.ALPHA, data: encodeCall("simSwapTaoForAlpha(uint16,uint64)", [netuid, BigInt(Math.round(tao * 1e9))]) },
        "latest",
      ],
    })),
  ];
  const { results } = await jsonRpcBatch(netOrUrl, reqs);
  const spotRaw = decodeUint(results[0]);
  const points = taoSizes.map((taoAmount, idx) => {
    const raoIn = BigInt(Math.round(taoAmount * 1e9));
    const alphaRaw = decodeUint(results[idx + 1]);
    return {
      taoIn: taoAmount,
      raoIn: raoIn.toString(),
      alphaOutRao: alphaRaw.toString(),
      alphaOut: Number((Number(alphaRaw) / 1e9).toFixed(6)),
    };
  });
  return { spotRaw: spotRaw.toString(), points };
}

export async function inspectSubnet(netOrUrl = "finney", netuid = 1, taoSizes = [1, 10, 50, 100]) {
  const calls = [
    { method: "eth_chainId", params: [] },
    { method: "eth_blockNumber", params: [] },
    { method: "eth_call", params: [{ to: ADDR.METAGRAPH, data: encodeCall("getUidCount(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.METAGRAPH, data: encodeCall("getHotkey(uint16,uint16)", [netuid, 0]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.ALPHA, data: encodeCall("getAlphaPrice(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.ALPHA, data: encodeCall("getTaoInPool(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.ALPHA, data: encodeCall("getAlphaInPool(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.ALPHA, data: encodeCall("getAlphaOutPool(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.SUBNET, data: encodeCall("getKappa(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.SUBNET, data: encodeCall("getImmunityPeriod(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.SUBNET, data: encodeCall("getYuma3Enabled(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.SUBNET, data: encodeCall("isSubnetDissolving(uint16)", [netuid]) }, "latest"] },
    { method: "eth_call", params: [{ to: ADDR.ALPHA, data: encodeCall("getSubnetMechanism(uint16)", [netuid]) }, "latest"] },
    ...taoSizes.map((tao) => ({
      method: "eth_call",
      params: [
        { to: ADDR.ALPHA, data: encodeCall("simSwapTaoForAlpha(uint16,uint64)", [netuid, BigInt(Math.round(tao * 1e9))]) },
        "latest",
      ],
    })),
  ];

  const { rpcUrl, netName, results } = await jsonRpcBatch(netOrUrl, calls, 20000);
  const [
    chainHex,
    blockHex,
    uidCountHex,
    hotkey0Hex,
    alphaPriceHex,
    taoPoolHex,
    alphaPoolHex,
    alphaOutHex,
    kappaHex,
    immunityHex,
    yuma3Hex,
    dissolvingHex,
    mechanismHex,
    ...swapHexes
  ] = results;

  const taoPoolRao = decodeUint(taoPoolHex);
  const alphaPoolRao = decodeUint(alphaPoolHex);
  const alphaOutRao = decodeUint(alphaOutHex);
  const alphaPriceRaw = decodeUint(alphaPriceHex);
  const spotTaoPerAlpha = alphaPoolRao > 0n ? Number(taoPoolRao) / Number(alphaPoolRao) : 0;

  const swapCurve = taoSizes.map((taoAmount, idx) => {
    const raoIn = BigInt(Math.round(taoAmount * 1e9));
    const alphaRaw = decodeUint(swapHexes[idx]);
    const alphaOut = Number((Number(alphaRaw) / 1e9).toFixed(6));
    const execTaoPerAlpha = alphaOut > 0 ? taoAmount / alphaOut : 0;
    const priceImpactPct =
      spotTaoPerAlpha > 0 && execTaoPerAlpha > spotTaoPerAlpha
        ? Number((((execTaoPerAlpha - spotTaoPerAlpha) / spotTaoPerAlpha) * 100).toFixed(4))
        : 0;
    return {
      taoIn: taoAmount,
      raoIn: raoIn.toString(),
      alphaOutRao: alphaRaw.toString(),
      alphaOut,
      effectiveTaoPerAlpha: Number(execTaoPerAlpha.toFixed(8)),
      priceImpactPct,
    };
  });

  return {
    network: netName,
    rpcUrl,
    chainId: Number(BigInt(chainHex)),
    blockNumber: Number(BigInt(blockHex)),
    netuid,
    metagraph: {
      uidCount: Number(decodeUint(uidCountHex)),
      uid0Hotkey: decodeBytes32(hotkey0Hex),
    },
    subnet: {
      kappa: Number(decodeUint(kappaHex)),
      immunityPeriodBlocks: Number(decodeUint(immunityHex)),
      yuma3Enabled: decodeBool(yuma3Hex),
      isDissolving: decodeBool(dissolvingHex),
      mechanism: Number(decodeUint(mechanismHex)),
    },
    alphaPool: {
      alphaPriceRaw: alphaPriceRaw.toString(),
      alphaPriceTaoApprox: Number((Number(alphaPriceRaw) / 1e18).toFixed(8)),
      taoInPoolRao: taoPoolRao.toString(),
      taoInPool: Number((Number(taoPoolRao) / 1e9).toFixed(4)),
      alphaInPoolRao: alphaPoolRao.toString(),
      alphaInPool: Number((Number(alphaPoolRao) / 1e9).toFixed(4)),
      alphaOutPoolRao: alphaOutRao.toString(),
      alphaOutPool: Number((Number(alphaOutRao) / 1e9).toFixed(4)),
      spotRatioTaoPerAlpha: Number(spotTaoPerAlpha.toFixed(8)),
    },
    swapCurve,
    timestampUtc: new Date().toISOString(),
  };
}

export async function verifyLiveRegistry(netOrUrl = "finney") {
  const subtensorList = PRECOMPILES.filter((x) => x.category === "Subtensor");
  const selAddStake = selector("addStakeLimit(bytes32,uint256,uint256,bool,uint256)");
  const calls = subtensorList.map((p) => ({
    method: "eth_call",
    params: [{ to: ADDR.REGISTRY, data: encodeCall("getPrecompileStatus(address,bytes4)", [p.address, selAddStake]) }, "latest"],
  }));

  const { rpcUrl, netName, results } = await jsonRpcBatch(netOrUrl, calls, 20000);
  const decoded = subtensorList.map((p, idx) => {
    const raw = results[idx];
    const tupleOffset = Number(decodeUint(raw, 0)) / 32;
    const isDeprecated = decodeBool(raw, tupleOffset + 0);
    const isDisabled = decodeBool(raw, tupleOffset + 1);
    const newPrecompile = decodeAddress(raw, tupleOffset + 2);
    const msgRelOffset = Number(decodeUint(raw, tupleOffset + 4));
    const message = decodeUtf8String(raw, tupleOffset * 32 + msgRelOffset);
    return {
      address: p.address,
      name: p.name,
      isDeprecated,
      isDisabled,
      newPrecompile,
      message,
    };
  });
  return { network: netName, rpcUrl, checkedCount: decoded.length, results: decoded };
}
