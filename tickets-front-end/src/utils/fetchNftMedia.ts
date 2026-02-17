import { ipfsToHttps } from "./ipfs";

interface NftMetadata {
    image?: string;
    animation_url?: string;
  }

// fetch the nft media url from the baseURI, return the url in https format
export async function fetchNftMediaUrl(baseURI: string): Promise<string> {
    const normalizedBaseUri = baseURI.endsWith("/") ? baseURI : `${baseURI}/`;
    const metadataUrl = ipfsToHttps(`${normalizedBaseUri}1.json`);
  
    const res = await fetch(metadataUrl);
    if (!res.ok) {
      throw new Error(`Failed to fetch metadata (${res.status})`);
    }
  
    const data = (await res.json()) as NftMetadata;
    const src = data.animation_url ?? data.image;
    if (!src) {
      throw new Error("Metadata has no animation_url or image");
    }
  
    return ipfsToHttps(src);
  }