import { selector } from "./keccak.mjs";

export function encodeUintWord(val) {
  const bi = BigInt(val);
  if (bi < 0n) throw new Error(`Negative uint value: ${val}`);
  return bi.toString(16).padStart(64, "0");
}

export function encodeAddressWord(addr) {
  const clean = addr.toLowerCase().replace(/^0x/, "");
  if (!/^[0-9a-f]{40}$/.test(clean)) throw new Error(`Invalid EVM address: ${addr}`);
  return clean.padStart(64, "0");
}

export function encodeBytes4Word(b4) {
  const clean = b4.toLowerCase().replace(/^0x/, "");
  if (!/^[0-9a-f]{8}$/.test(clean)) throw new Error(`Invalid bytes4 selector: ${b4}`);
  return clean.padEnd(64, "0");
}

export function encodeBytes32Word(b32) {
  const clean = b32.toLowerCase().replace(/^0x/, "");
  if (!/^[0-9a-f]{64}$/.test(clean)) throw new Error(`Invalid bytes32: ${b32}`);
  return clean;
}

export function encodeBoolWord(flag) {
  return (flag ? 1n : 0n).toString(16).padStart(64, "0");
}

export function encodeCall(sig, args = []) {
  const sel = selector(sig);
  const inner = sig.slice(sig.indexOf("(") + 1, sig.lastIndexOf(")"));
  const types = inner.trim() ? inner.split(",").map((s) => s.trim()) : [];
  if (types.length !== args.length) {
    throw new Error(`Argument count mismatch for ${sig}: expected ${types.length}, got ${args.length}`);
  }
  const words = types.map((t, i) => {
    const v = args[i];
    if (/^u?int\d*$/.test(t)) return encodeUintWord(v);
    if (t === "address") return encodeAddressWord(v);
    if (t === "bytes4") return encodeBytes4Word(v);
    if (t === "bytes32") return encodeBytes32Word(v);
    if (t === "bool") return encodeBoolWord(v);
    throw new Error(`Unsupported static ABI type: ${t}`);
  });
  return sel + words.join("");
}

export function readWord(hexData, index = 0) {
  const clean = (hexData || "0x").replace(/^0x/, "");
  const start = index * 64;
  if (clean.length < start + 64) {
    throw new Error(`ABI return data too short for word ${index}: len=${clean.length}`);
  }
  return clean.slice(start, start + 64);
}

export function decodeUint(hexData, wordIdx = 0) {
  return BigInt("0x" + readWord(hexData, wordIdx));
}

export function decodeBool(hexData, wordIdx = 0) {
  return decodeUint(hexData, wordIdx) !== 0n;
}

export function decodeAddress(hexData, wordIdx = 0) {
  return "0x" + readWord(hexData, wordIdx).slice(24);
}

export function decodeBytes32(hexData, wordIdx = 0) {
  return "0x" + readWord(hexData, wordIdx);
}

export function decodeUtf8String(hexData, offsetBytes) {
  const clean = (hexData || "0x").replace(/^0x/, "");
  const startWord = offsetBytes / 32;
  const byteLen = Number(decodeUint(hexData, startWord));
  const dataHexStart = (startWord + 1) * 64;
  const slice = clean.slice(dataHexStart, dataHexStart + byteLen * 2);
  const bytes = new Uint8Array(byteLen);
  for (let i = 0; i < byteLen; i++) {
    bytes[i] = parseInt(slice.slice(i * 2, i * 2 + 2), 16);
  }
  return new TextDecoder().decode(bytes);
}
