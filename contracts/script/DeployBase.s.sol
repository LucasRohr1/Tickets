// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {EventManager} from "../src/EventManager.sol";
import {Marketplace} from "../src/Marketplace.sol";

/**
 * @title DeployBaseScript
 * @notice Deployment script for Base Sepolia testnet
 * 
 * Usage:
 *   forge script script/DeployBase.s.sol:DeployBaseScript --rpc-url base_sepolia --broadcast --verify -vvvv
 */
contract DeployBaseScript is Script {
    
    address USDC_ADDRESS;
    address INITIAL_OWNER;
    address PROTOCOL_FEE_RECIPIENT;
    string BASE_TOKEN_URI;
    uint256 deployerPrivateKey;
    
    function run() external {
        // Load environment variables
        USDC_ADDRESS = vm.envAddress("USDC_ADDRESS_BASE_SEPOLIA");
        INITIAL_OWNER = vm.envAddress("INITIAL_OWNER");
        deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        PROTOCOL_FEE_RECIPIENT = vm.envOr("PROTOCOL_FEE_RECIPIENT", INITIAL_OWNER);
        BASE_TOKEN_URI = vm.envOr("BASE_TOKEN_URI", string("ipfs://"));
        
        console2.log("==== DEPLOYING TO BASE SEPOLIA ====");
        console2.log("Owner:", INITIAL_OWNER);
        console2.log("USDC:", USDC_ADDRESS);
        console2.log("Protocol Fee Recipient:", PROTOCOL_FEE_RECIPIENT);
        console2.log("");
        
        vm.startBroadcast(deployerPrivateKey);
        
        // ============================================
        // STEP 1: Deploy EventManager
        // ============================================
        console2.log("1. Deploying EventManager Implementation...");
        EventManager eventManagerImplementation = new EventManager();
        console2.log("   Implementation:", address(eventManagerImplementation));
        
        console2.log("2. Deploying EventManager Proxy...");
        bytes memory eventManagerInitData = abi.encodeCall(
            EventManager.initialize,
            (USDC_ADDRESS, address(0), BASE_TOKEN_URI, PROTOCOL_FEE_RECIPIENT)
        );
        ERC1967Proxy eventManagerProxy = new ERC1967Proxy(
            address(eventManagerImplementation),
            eventManagerInitData
        );
        console2.log("   Proxy:", address(eventManagerProxy));
        
        // ============================================
        // STEP 2: Deploy Marketplace
        // ============================================
        console2.log("3. Deploying Marketplace Implementation...");
        Marketplace marketplaceImpl = new Marketplace();
        console2.log("   Implementation:", address(marketplaceImpl));
        
        console2.log("4. Deploying Marketplace Proxy...");
        bytes memory marketplaceInitData = abi.encodeCall(
            Marketplace.initialize,
            (USDC_ADDRESS, address(eventManagerProxy))
        );
        ERC1967Proxy marketplaceProxy = new ERC1967Proxy(
            address(marketplaceImpl),
            marketplaceInitData
        );
        console2.log("   Proxy:", address(marketplaceProxy));
        
        // ============================================
        // STEP 3: Configure Contracts
        // ============================================
        console2.log("5. Configuring EventManager with Marketplace...");
        EventManager(address(eventManagerProxy)).updateMarketplace(address(marketplaceProxy));
        console2.log("   Marketplace configured successfully");
        
        vm.stopBroadcast();
        
        // ============================================
        // STEP 4: Display Results
        // ============================================
        console2.log("");
        console2.log("==== DEPLOYMENT SUCCESSFUL ====");
        console2.log("EventManager Proxy:", address(eventManagerProxy));
        console2.log("Marketplace Proxy:", address(marketplaceProxy));
        console2.log("");
        console2.log("Copy these addresses to your frontend constants.ts!");
    }
}
