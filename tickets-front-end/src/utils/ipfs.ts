/**
 * IPFS utility: converts ipfs:// URIs to HTTPS via a public gateway.
 * Browsers cannot resolve ipfs:// directly, so we need an HTTP gateway.
 */

const DEFAULT_GATEWAY = "https://ipfs.io";

/**
 * Converts an ipfs:// URI to an HTTPS URL usable in browsers.
 * @param ipfsUri - e.g. "ipfs://bafybeicq.../1.json"
 * @param gateway - Optional gateway base (default: ipfs.io)
 */
export function ipfsToHttps(ipfsUri: string, gateway = DEFAULT_GATEWAY): string {
  if (!ipfsUri.startsWith("ipfs://")) return ipfsUri;
  const path = ipfsUri.replace("ipfs://", "");
  return `${gateway}/ipfs/${path}`;
}
