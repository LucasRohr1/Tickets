"use client";

import { getDefaultConfig } from "@rainbow-me/rainbowkit";
import {anvil, sepolia, baseSepolia} from "wagmi/chains";

export default getDefaultConfig({
  appName: "Tickets",
  projectId: process.env.NEXT_PUBLIC_PROJECT_ID!,
  chains: [anvil, sepolia, baseSepolia],
  ssr: false
});