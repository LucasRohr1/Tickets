import eventManagerAbiJson from "./eventManagerAbi.json";

// Chain IDs
export const SEPOLIA_CHAIN_ID = 11155111;
export const ANVIL_CHAIN_ID = 31337;
export const BASE_SEPOLIA_CHAIN_ID = 84532;

// Block explorer (Base Sepolia only for now)
export const BASE_SEPOLIA_EXPLORER_URL = "https://sepolia.basescan.org";

/** Builds transaction URL for Base Sepolia */
export function getExplorerTxUrl(txHash: string): string {
  return `${BASE_SEPOLIA_EXPLORER_URL}/tx/${txHash}`;
}

// Contract addresses mapping
interface ChainConfig {
  eventManager: string;
  usdc: string;
}

export const chainsToEventManager: Record<number, ChainConfig> = {
  [SEPOLIA_CHAIN_ID]: {
    eventManager: "0x4bfd09e9492316cbfc125c29ab1c6b1a1283ee11",
    usdc: "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238",
  },
  [BASE_SEPOLIA_CHAIN_ID]: {
    eventManager: "0x9c054f298e00c0277B620dBDa959CD1D4A831a77",
    usdc: "0x036CbD53842c5426634e7929541eC2318f3dCF7e",
  },
  [ANVIL_CHAIN_ID]: {
    eventManager: "0x5FbDB2315678afecb367f032d93F642f64180aa3",
    usdc: "0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512",
  },
} as const;

// ERC20 ABI (USDC)
export const erc20Abi = [
  {
    type: "function",
    name: "allowance",
    inputs: [
      { name: "owner", type: "address", internalType: "address" },
      { name: "spender", type: "address", internalType: "address" },
    ],
    outputs: [{ name: "", type: "uint256", internalType: "uint256" }],
    stateMutability: "view",
  },
  {
    type: "function",
    name: "approve",
    inputs: [
      { name: "spender", type: "address", internalType: "address" },
      { name: "value", type: "uint256", internalType: "uint256" },
    ],
    outputs: [{ name: "", type: "bool", internalType: "bool" }],
    stateMutability: "nonpayable",
  },
  {
    type: "function",
    name: "balanceOf",
    inputs: [{ name: "account", type: "address", internalType: "address" }],
    outputs: [{ name: "", type: "uint256", internalType: "uint256" }],
    stateMutability: "view",
  },
] as const;

// EventManager ABI (from compiled contract artifact)
export const eventManagerAbi = eventManagerAbiJson;
