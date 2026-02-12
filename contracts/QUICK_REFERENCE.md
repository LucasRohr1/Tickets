# Quick Reference - Deployment Commands

## 🚀 Quick Start (First Time)

```bash
# 1. Configure environment
cp .env.example .env
# Edit .env with your values

# 2. Check configuration
./check-config.sh

# 3. Deploy to testnet
make deploy-base-sepolia
```

## 📋 Common Commands

### Configuration
```bash
# Check if everything is configured correctly
./check-config.sh

# Check wallet balance
cast balance YOUR_ADDRESS --rpc-url $BASE_SEPOLIA_RPC_URL

# Get deployer address from private key
cast wallet address --private-key $DEPLOYER_PRIVATE_KEY
```

### Building & Testing
```bash
# Install dependencies
forge install

# Build contracts
forge build

# Run all tests
forge test -vvv

# Run specific test
forge test --match-test testCreateEvent -vvv

# Gas report
forge test --gas-report

# Coverage report
forge coverage
```

### Deployment
```bash
# Deploy to Base Sepolia (testnet)
make deploy-base-sepolia

# Deploy to Base Mainnet (production)
make deploy-base

# Or use forge directly
forge script script/Deploy.s.sol:DeployScript \
    --rpc-url base_sepolia \
    --broadcast \
    --verify \
    -vvvv
```

### Verification (if auto-verify fails)
```bash
# Verify on Base Sepolia
make verify-base-sepolia CONTRACT=0xYOUR_CONTRACT_ADDRESS

# Verify on Base Mainnet
make verify-base CONTRACT=0xYOUR_CONTRACT_ADDRESS
```

### Interaction (after deployment)
```bash
# Get contract owner
cast call 0xCONTRACT_ADDRESS "owner()(address)" --rpc-url base_sepolia

# Get EventManager version
cast call 0xEVENT_MANAGER_ADDRESS "version()(string)" --rpc-url base_sepolia

# Check if address is whitelisted payment token
cast call 0xEVENT_MANAGER_ADDRESS \
    "isWhitelistedPaymentToken(address)(bool)" \
    0xTOKEN_ADDRESS \
    --rpc-url base_sepolia
```

## 🔗 Important Links

### Base Sepolia (Testnet)
- **Faucet**: https://www.alchemy.com/faucets/base-sepolia
- **Explorer**: https://sepolia.basescan.org
- **RPC**: https://sepolia.base.org
- **Chain ID**: 84532

### Base Mainnet
- **Explorer**: https://basescan.org
- **RPC**: https://mainnet.base.org
- **Chain ID**: 8453
- **Bridge**: https://bridge.base.org

### Services
- **Alchemy** (RPC): https://www.alchemy.com/
- **Basescan** (Verification): https://basescan.org/myapikey
- **OpenZeppelin**: https://docs.openzeppelin.com/

## 📁 File Structure

```
contracts/
├── .env                    # Your configuration (DO NOT COMMIT)
├── .env.example            # Template for .env
├── foundry.toml            # Foundry configuration
├── Makefile                # Deployment commands
├── check-config.sh         # Configuration checker
├── SETUP.md                # Setup guide
├── DEPLOYMENT.md           # Detailed deployment guide
├── README.md               # Project overview
├── src/                    # Smart contracts
├── test/                   # Tests
├── script/                 # Deployment scripts (to be created)
└── deployments/            # Deployed addresses
```

## ⚠️ Security Reminders

- ✅ Use a separate wallet for deployment
- ✅ Never commit `.env` file
- ✅ Test on testnet first
- ✅ Keep private keys secure
- ✅ Use hardware wallet for mainnet
- ✅ Verify contracts on Basescan

## 🐛 Troubleshooting

### "Insufficient funds"
```bash
# Check balance
cast balance YOUR_ADDRESS --rpc-url $BASE_SEPOLIA_RPC_URL

# Get testnet ETH
# Visit: https://www.alchemy.com/faucets/base-sepolia
```

### "RPC not responding"
```bash
# Test RPC connection
cast block-number --rpc-url $BASE_SEPOLIA_RPC_URL

# Try alternative RPC
export BASE_SEPOLIA_RPC_URL=https://sepolia.base.org
```

### "Verification failed"
```bash
# Manual verification
forge verify-contract \
    0xCONTRACT_ADDRESS \
    src/EventManager.sol:EventManager \
    --chain base_sepolia \
    --watch
```

## 📊 Gas Estimates

### Deployment Costs (Base Sepolia - Testnet)
- EventManager: ~0.015 ETH
- Marketplace: ~0.012 ETH
- Configuration: ~0.003 ETH
- **Total**: ~0.03 ETH

### Deployment Costs (Base Mainnet)
- Similar to testnet but with real ETH
- Estimate: $10-30 USD depending on gas prices

## 🎯 Next Steps After Deployment

1. ✅ Save contract addresses from `deployments/base-sepolia.json`
2. ✅ Verify contracts on Basescan
3. ✅ Update frontend `.env` with addresses
4. ✅ Test event creation
5. ✅ Test ticket purchase
6. ✅ Test marketplace listing
7. ✅ Document any issues
8. ✅ Deploy to mainnet when ready

## 📞 Support

- **Foundry Book**: https://book.getfoundry.sh/
- **Base Discord**: https://discord.gg/buildonbase
- **OpenZeppelin Forum**: https://forum.openzeppelin.com/
