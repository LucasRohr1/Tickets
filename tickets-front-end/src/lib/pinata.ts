import { PinataSDK } from "pinata-web3";

export const pinata = new PinataSDK({
  pinataJwt: process.env.PINATA_JWT!,
});

export async function uploadFilesToPinata(files: File[]): Promise<string> {
  const upload = await pinata.upload.fileArray(files);
  return upload.IpfsHash;
}