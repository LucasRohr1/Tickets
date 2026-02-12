// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {EventManager} from "../src/EventManager.sol";
import {Marketplace} from "../src/Marketplace.sol";

/**
 * @title DeployScript
 * @notice Main deployment script for the Tickets platform
 * @dev Deploys EventManager and Marketplace with UUPS proxy pattern
 * 
 * Usage:
 *   forge script script/Deploy.s.sol:DeployScript --rpc-url sepolia --broadcast --verify -vvvv
 */
contract DeployScript is Script {
    
    // ============================================
    // STATE VARIABLES (from .env)
    // ============================================
    
    address USDC_ETH_SEPOLIA_ADDRESS;
    address INITIAL_OWNER;
    address PROTOCOL_FEE_RECIPIENT;
    string BASE_TOKEN_URI;
    uint256 deployerPrivateKey;
    
    // ============================================
    // MAIN DEPLOYMENT FUNCTION
    // ============================================
    
    function run() external {
        // Load environment variables
        USDC_ETH_SEPOLIA_ADDRESS = vm.envAddress("USDC_ADDRESS_SEPOLIA");
        INITIAL_OWNER = vm.envAddress("INITIAL_OWNER");
        deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        
        // Load or set default values for optional config
        PROTOCOL_FEE_RECIPIENT = vm.envOr("PROTOCOL_FEE_RECIPIENT", INITIAL_OWNER);
        BASE_TOKEN_URI = vm.envOr("BASE_TOKEN_URI", string("ipfs://"));
        
        console2.log("==== STARTING DEPLOYMENT ====");
        //console2.log("Deployer:", vm.addr(deployerPrivateKey));
        console2.log("Owner:", INITIAL_OWNER);
        console2.log("USDC:", USDC_ETH_SEPOLIA_ADDRESS);
        console2.log("Protocol Fee Recipient:", PROTOCOL_FEE_RECIPIENT);
        console2.log("Base Token URI:", BASE_TOKEN_URI);
        console2.log("");
        
        // Start broadcasting transactions
        vm.startBroadcast(deployerPrivateKey);
        
        // ============================================
        // STEP 1: Deploy EventManager
        // ============================================
        console2.log("1. Deploying EventManager Implementation...");
        EventManager eventManagerImplementation = new EventManager();
        console2.log("   EventManager Implementation:", address(eventManagerImplementation));
        
        console2.log("2. Deploying EventManager Proxy...");
        bytes memory eventManagerInitData = abi.encodeCall(
            EventManager.initialize,
            (
                USDC_ETH_SEPOLIA_ADDRESS,    // _usdc
                address(0),                   // _marketplace (will be set later)
                BASE_TOKEN_URI,               // _baseTokenURI
                PROTOCOL_FEE_RECIPIENT        // _protocolFeeRecipient
            )
        );
        ERC1967Proxy eventManagerProxy = new ERC1967Proxy(
            address(eventManagerImplementation),
            eventManagerInitData
        );
        console2.log("   EventManager Proxy:", address(eventManagerProxy));
        
        // ============================================
        // STEP 2: Deploy Marketplace
        // ============================================
        console2.log("3. Deploying Marketplace Implementation...");
        Marketplace marketplaceImpl = new Marketplace();
        console2.log("   Marketplace Implementation:", address(marketplaceImpl));
        
        console2.log("4. Deploying Marketplace Proxy...");
        bytes memory marketplaceInitData = abi.encodeCall(
            Marketplace.initialize,
            (
                USDC_ETH_SEPOLIA_ADDRESS,     // _usdc
                address(eventManagerProxy)     // _eventManager
            )
        );
        ERC1967Proxy marketplaceProxy = new ERC1967Proxy(
            address(marketplaceImpl),
            marketplaceInitData
        );
        console2.log("   Marketplace Proxy:", address(marketplaceProxy));
        
        // ============================================
        // STEP 3: Configure Contracts
        // ============================================
        console2.log("5. Configuring EventManager with Marketplace...");
        EventManager(address(eventManagerProxy)).updateMarketplace(address(marketplaceProxy));
        console2.log("   Marketplace updated in EventManager");
        
        // Stop broadcasting transactions
        vm.stopBroadcast();
        
        // ============================================
        // STEP 4: Display Results
        // ============================================
        console2.log("");
        console2.log("==== DEPLOYMENT SUCCESSFUL ====");
        console2.log("");
        console2.log("EventManager:");
        console2.log("  Proxy:          ", address(eventManagerProxy));
        console2.log("  Implementation: ", address(eventManagerImplementation));
        console2.log("");
        console2.log("Marketplace:");
        console2.log("  Proxy:          ", address(marketplaceProxy));
        console2.log("  Implementation: ", address(marketplaceImpl));
        console2.log("");
        console2.log("Configuration:");
        console2.log("  Owner:          ", INITIAL_OWNER);
        console2.log("  USDC:           ", USDC_ETH_SEPOLIA_ADDRESS);
        console2.log("");
        console2.log("Next steps:");
        console2.log("1. Verify contracts on Etherscan");
        console2.log("2. Save addresses to deployments/sepolia.json");
        console2.log("3. Update frontend .env with contract addresses");
        console2.log("");
        console2.log("Verification commands:");
        console2.log("forge verify-contract", address(eventManagerProxy), "src/EventManager.sol:EventManager --chain sepolia --watch");
        console2.log("forge verify-contract", address(marketplaceProxy), "src/Marketplace.sol:Marketplace --chain sepolia --watch");
    }
}
