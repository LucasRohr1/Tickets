import {
  useWriteContract,
  useWaitForTransactionReceipt,
  useChainId
} from "wagmi";
import { parseUnits } from "viem";
import { chainsToEventManager, eventManagerAbi } from "../app/constants";
import { useState } from "react";

export function useCreateEvent() {
  const chainId = useChainId();
  const address = chainsToEventManager[chainId]?.eventManager as `0x${string}`;

  const { writeContractAsync, error: writeError } = useWriteContract();
  const [hash, setHash] = useState<`0x${string}` | undefined>();

  const { isLoading: isConfirming, isSuccess } =
    useWaitForTransactionReceipt({ hash });

  const createEventOnChain = async (data: {
    name: string;
    unixTimestamp: number;
    capacity: number;
    price: string;
    maxPerUser: number;
    baseURI: string;
  }) => {
    if (!address) throw new Error("Contract not found on this chain");

    const txHash = await writeContractAsync({
      address,
      abi: eventManagerAbi,
      functionName: "createEvent",
      args: [
        data.name,
        BigInt(data.unixTimestamp),
        BigInt(data.capacity),
        parseUnits(data.price, 6),
        BigInt(data.maxPerUser),
        data.baseURI,
      ],
    });

    setHash(txHash);
    return txHash;
  };

  return {
    createEventOnChain,
    isProcessing: isConfirming,
    isSuccess,
    hash,
    error: writeError,
  };
}
