# Deployment Guide

This guide explains how to deploy the Tickets smart contracts to various networks.

## Prerequisites

### 1. Install Foundry

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 2. Install Dependencies

```bash
cd contracts
make install
# or
forge install
```

### 3. Configure Environment Variables

Copy `.env.example` to `.env` and fill in your values:

```bash
cp .env.example .env
```

Required variables:
- **RPC URLs**: Get from [Alchemy](https://www.alchemy.com/) or [Infura](https://infura.io/)
- **Private Keys**: Your deployer wallet (needs ETH for gas)
- **API Keys**: From [Etherscan](https://etherscan.io/myapikey) and [Basescan](https://basescan.org/myapikey)

### 4. Get Testnet ETH

For Base Sepolia:
- [Alchemy Base Sepolia Faucet](https://www.alchemy.com/faucets/base-sepolia)
- [Coinbase Wallet Faucet](https://portal.cdp.coinbase.com/products/faucet)

You'll need ~0.1 ETH for deployment.

## Deployment Steps

### Option 1: Using Makefile (Recommended)

#### Deploy to Base Sepolia (Testnet)

```bash
make deploy-base-sepolia
```

#### Deploy to Base Mainnet (Production)

```bash
make deploy-base
```

### Option 2: Using Forge Script Directly

#### Deploy to Base Sepolia

```bash
forge script script/Deploy.s.sol:DeployScript \
    --rpc-url base_sepolia \
    --broadcast \
    --verify \
    -vvvv
```

#### Deploy to Base Mainnet

```bash
forge script script/Deploy.s.sol:DeployScript \
    --rpc-url base \
    --broadcast \
    --verify \
    -vvvv
```

### Option 3: Using Foundry Keystore (More Secure)

First, import your private key into Foundry's encrypted keystore:

```bash
cast wallet import deployer --interactive
```

Then deploy using the keystore:

```bash
forge script script/Deploy.s.sol:DeployScript \
    --rpc-url base_sepolia \
    --account deployer \
    --sender YOUR_ADDRESS \
    --broadcast \
    --verify \
    -vvvv
```

## What Gets Deployed

The deployment script will:

1. **Deploy EventManager Implementation**
   - UUPS upgradeable proxy pattern
   - Manages event creation and primary ticket sales

2. **Deploy EventManager Proxy**
   - Points to implementation
   - Initializes with owner address

3. **Deploy Marketplace Implementation**
   - UUPS upgradeable proxy pattern
   - Manages secondary ticket sales

4. **Deploy Marketplace Proxy**
   - Points to implementation
   - Initializes with EventManager address

5. **Configure Contracts**
   - Set Marketplace address in EventManager
   - Transfer ownership if needed

6. **Verify Contracts**
   - Automatically verifies on Basescan/Etherscan

## After Deployment

### 1. Save Contract Addresses

The deployment script will output addresses. Save them in `deployments/<network>.json`:

```json
{
  "network": "base-sepolia",
  "chainId": 84532,
  "deployedAt": "2026-02-11T...",
  "contracts": {
    "EventManager": "0x...",
    "EventManagerImplementation": "0x...",
    "Marketplace": "0x...",
    "MarketplaceImplementation": "0x..."
  }
}
```

### 2. Verify Contracts (if auto-verify failed)

```bash
# EventManager
make verify-base-sepolia CONTRACT=0xYOUR_PROXY_ADDRESS

# Marketplace
make verify-base-sepolia CONTRACT=0xYOUR_PROXY_ADDRESS
```

### 3. Update Frontend Configuration

Update your frontend `.env` with the deployed addresses:

```bash
NEXT_PUBLIC_EVENT_MANAGER_ADDRESS=0x...
NEXT_PUBLIC_MARKETPLACE_ADDRESS=0x...
NEXT_PUBLIC_CHAIN_ID=84532
```

## Testing Deployment

### 1. Verify Contract is Deployed

```bash
cast code 0xYOUR_CONTRACT_ADDRESS --rpc-url base_sepolia
```

### 2. Check Owner

```bash
cast call 0xYOUR_CONTRACT_ADDRESS "owner()(address)" --rpc-url base_sepolia
```

### 3. Test Basic Functionality

```bash
# Get EventManager version
cast call 0xEVENT_MANAGER_ADDRESS "version()(string)" --rpc-url base_sepolia
```

## Upgrading Contracts

Since EventManager and Marketplace use UUPS pattern, they can be upgraded:

### 1. Deploy New Implementation

```bash
forge script script/UpgradeEventManager.s.sol:UpgradeEventManagerScript \
    --rpc-url base_sepolia \
    --broadcast \
    --verify \
    -vvvv
```

### 2. Verify Upgrade

```bash
# Check implementation address
cast call 0xPROXY_ADDRESS \
    "implementation()(address)" \
    --rpc-url base_sepolia
```

## Troubleshooting

### "Insufficient funds for gas"
- Ensure your deployer wallet has enough ETH
- Check balance: `cast balance YOUR_ADDRESS --rpc-url base_sepolia`

### "Nonce too low"
- Reset nonce: `cast nonce YOUR_ADDRESS --rpc-url base_sepolia`

### "Contract verification failed"
- Manually verify using Makefile: `make verify-base-sepolia CONTRACT=0x...`
- Or use Basescan web interface

### "RPC URL not responding"
- Check your Alchemy/Infura API key is correct
- Try alternative RPC: `https://sepolia.base.org`

## Security Checklist

Before deploying to mainnet:

- [ ] All tests passing (`make test`)
- [ ] Code audited (if handling significant value)
- [ ] Private keys secured (use hardware wallet for mainnet)
- [ ] Owner address is correct multisig (not EOA)
- [ ] Contract verified on Basescan
- [ ] Tested on testnet first
- [ ] Emergency pause mechanism tested
- [ ] Upgrade process documented

## Networks

### Base Sepolia (Testnet)
- Chain ID: 84532
- RPC: https://sepolia.base.org
- Explorer: https://sepolia.basescan.org
- Faucet: https://www.alchemy.com/faucets/base-sepolia

### Base Mainnet (Production)
- Chain ID: 8453
- RPC: https://mainnet.base.org
- Explorer: https://basescan.org
- Bridge: https://bridge.base.org

## Support

For issues or questions:
- Check [Foundry Book](https://book.getfoundry.sh/)
- Base Discord: https://discord.gg/buildonbase
- OpenZeppelin Forum: https://forum.openzeppelin.com/
