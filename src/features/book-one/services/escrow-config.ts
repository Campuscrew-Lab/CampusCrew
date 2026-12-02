import { StrKey } from "@stellar/stellar-sdk";
export type EscrowConfig = {
  contract: string;
  wasmHash: string;
  resolver: string;
};
const setting = (name: string) => process.env[name]?.trim();
function config(prefix: string): EscrowConfig | null {
  if (setting(prefix + "ENABLED") !== "true") return null;
  const contract = setting(prefix + "CONTRACT"),
    wasmHash = setting(prefix + "WASM_HASH")?.toLowerCase(),
    resolver = setting(prefix + "RESOLVER");
  return contract &&
    StrKey.isValidContract(contract) &&
    wasmHash &&
    /^[a-f0-9]{64}$/.test(wasmHash) &&
    resolver &&
    StrKey.isValidEd25519PublicKey(resolver)
    ? { contract, wasmHash, resolver }
    : null;
}
export const getEscrowConfig = () => config("STELLAR_ESCROW_");
// Diagnostics identify public configuration keys, never their values or secrets.
function configurationIssue(prefix: string): string | null {
  if (setting(prefix + "ENABLED") !== "true")
    return `${prefix}ENABLED must be true.`;
  if (!StrKey.isValidContract(setting(prefix + "CONTRACT") ?? ""))
    return `${prefix}CONTRACT is missing or invalid.`;
  if (!/^[a-f0-9]{64}$/i.test(setting(prefix + "WASM_HASH") ?? ""))
    return `${prefix}WASM_HASH must contain exactly 64 hexadecimal characters.`;
  if (!StrKey.isValidEd25519PublicKey(setting(prefix + "RESOLVER") ?? ""))
    return `${prefix}RESOLVER is missing or invalid.`;
  return null;
}
export function getFundedPostingIssue(): string | null {
  const issue = configurationIssue("STELLAR_ESCROW_") ??
    configurationIssue("STELLAR_FUNDED_");
  if (issue) return issue;
  const legacy = getEscrowConfig()!;
  const funded = config("STELLAR_FUNDED_")!;
  if (legacy.contract === funded.contract)
    return "STELLAR_FUNDED_CONTRACT must differ from STELLAR_ESCROW_CONTRACT.";
  if (legacy.resolver !== funded.resolver)
    return "STELLAR_FUNDED_RESOLVER must match STELLAR_ESCROW_RESOLVER.";
  return null;
}
export function getFundedPostingConfig() {
  const legacy = getEscrowConfig(),
    funded = config("STELLAR_FUNDED_");
  return legacy &&
    funded &&
    legacy.contract !== funded.contract &&
    legacy.resolver === funded.resolver
    ? funded
    : null;
}
export function escrowConfigFor(contract: string) {
  return (
    [getEscrowConfig(), getFundedPostingConfig()].find(
      (c) => c?.contract === contract,
    ) ?? null
  );
}
export function supportedEscrowContracts() {
  return [
    ...new Set(
      [getEscrowConfig()?.contract, getFundedPostingConfig()?.contract].filter(
        (v): v is string => Boolean(v),
      ),
    ),
  ];
}
