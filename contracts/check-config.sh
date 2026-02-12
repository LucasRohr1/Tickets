#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "========================================"
echo "Checking Deployment Configuration"
echo "========================================"
echo ""

# Load .env file
if [ -f .env ]; then
    source .env
    echo -e "${GREEN}✓${NC} .env file found"
else
    echo -e "${RED}✗${NC} .env file not found"
    echo "  Run: cp .env.example .env"
    exit 1
fi

# Check RPC URLs
echo ""
echo "Checking RPC URLs..."
if [ -z "$BASE_SEPOLIA_RPC_URL" ] || [ "$BASE_SEPOLIA_RPC_URL" = "https://base-sepolia.g.alchemy.com/v2/YOUR_API_KEY" ]; then
    echo -e "${RED}✗${NC} BASE_SEPOLIA_RPC_URL not configured"
else
    echo -e "${GREEN}✓${NC} BASE_SEPOLIA_RPC_URL configured"
    # Test connection
    if cast block-number --rpc-url $BASE_SEPOLIA_RPC_URL > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} Base Sepolia RPC is responding"
    else
        echo -e "${YELLOW}⚠${NC} Base Sepolia RPC connection failed"
    fi
fi

# Check Private Key
echo ""
echo "Checking Private Key..."
if [ -z "$DEPLOYER_PRIVATE_KEY" ] || [ "$DEPLOYER_PRIVATE_KEY" = "0x0000000000000000000000000000000000000000000000000000000000000000" ]; then
    echo -e "${RED}✗${NC} DEPLOYER_PRIVATE_KEY not configured"
else
    echo -e "${GREEN}✓${NC} DEPLOYER_PRIVATE_KEY configured"
    
    # Get address from private key
    ADDRESS=$(cast wallet address --private-key $DEPLOYER_PRIVATE_KEY 2>/dev/null)
    if [ ! -z "$ADDRESS" ]; then
        echo -e "${GREEN}✓${NC} Deployer address: $ADDRESS"
        
        # Check balance if RPC is configured
        if [ ! -z "$BASE_SEPOLIA_RPC_URL" ] && [ "$BASE_SEPOLIA_RPC_URL" != "https://base-sepolia.g.alchemy.com/v2/YOUR_API_KEY" ]; then
            BALANCE=$(cast balance $ADDRESS --rpc-url $BASE_SEPOLIA_RPC_URL 2>/dev/null)
            if [ ! -z "$BALANCE" ]; then
                BALANCE_ETH=$(cast --from-wei $BALANCE)
                echo -e "${GREEN}✓${NC} Balance on Base Sepolia: $BALANCE_ETH ETH"
                
                # Check if balance is sufficient
                if (( $(echo "$BALANCE_ETH < 0.01" | bc -l) )); then
                    echo -e "${YELLOW}⚠${NC} Low balance! You need at least 0.1 ETH for deployment"
                    echo "  Get testnet ETH: https://www.alchemy.com/faucets/base-sepolia"
                fi
            fi
        fi
    else
        echo -e "${RED}✗${NC} Invalid private key format"
    fi
fi

# Check API Keys
echo ""
echo "Checking API Keys..."
if [ -z "$BASESCAN_API_KEY" ] || [ "$BASESCAN_API_KEY" = "YOUR_BASESCAN_API_KEY" ]; then
    echo -e "${YELLOW}⚠${NC} BASESCAN_API_KEY not configured (contract verification will fail)"
else
    echo -e "${GREEN}✓${NC} BASESCAN_API_KEY configured"
fi

# Check Foundry installation
echo ""
echo "Checking Foundry installation..."
if command -v forge &> /dev/null; then
    FORGE_VERSION=$(forge --version | head -n 1)
    echo -e "${GREEN}✓${NC} Foundry installed: $FORGE_VERSION"
else
    echo -e "${RED}✗${NC} Foundry not installed"
    echo "  Install: curl -L https://foundry.paradigm.xyz | bash && foundryup"
fi

# Check if dependencies are installed
echo ""
echo "Checking dependencies..."
if [ -d "lib/openzeppelin-contracts-upgradeable" ]; then
    echo -e "${GREEN}✓${NC} OpenZeppelin dependencies installed"
else
    echo -e "${RED}✗${NC} Dependencies not installed"
    echo "  Run: forge install"
fi

# Summary
echo ""
echo "========================================"
echo "Configuration Summary"
echo "========================================"

READY=true

if [ -z "$BASE_SEPOLIA_RPC_URL" ] || [ "$BASE_SEPOLIA_RPC_URL" = "https://base-sepolia.g.alchemy.com/v2/YOUR_API_KEY" ]; then
    READY=false
fi

if [ -z "$DEPLOYER_PRIVATE_KEY" ] || [ "$DEPLOYER_PRIVATE_KEY" = "0x0000000000000000000000000000000000000000000000000000000000000000" ]; then
    READY=false
fi

if [ "$READY" = true ]; then
    echo -e "${GREEN}✓ Ready for deployment!${NC}"
    echo ""
    echo "Next steps:"
    echo "  1. Ensure you have enough testnet ETH"
    echo "  2. Run: make deploy-base-sepolia"
else
    echo -e "${RED}✗ Not ready for deployment${NC}"
    echo ""
    echo "Please configure missing items in .env file"
fi

echo ""
