# Setup Guide - Quick Start

Follow these steps to configure your environment for deployment.

## Step 1: Configure Environment Variables

1. Copy the example file:
```bash
cp .env.example .env
```

2. Edit `.env` and fill in your values:

### Get RPC URL (Alchemy - Free)

1. Go to https://www.alchemy.com/
2. Sign up / Log in
3. Create a new app:
   - **Chain**: Base
   - **Network**: Base Sepolia (for testing)
4. Copy the HTTPS URL
5. Paste it in `.env` as `BASE_SEPOLIA_RPC_URL`

### Get Private Key

⚠️ **IMPORTANT**: Use a NEW wallet for deployment, not your main wallet!

1. Create a new wallet in MetaMask
2. Export the private key:
   - Click the 3 dots → Account Details → Export Private Key
3. Paste it in `.env` as `DEPLOYER_PRIVATE_KEY`

### Get Testnet ETH

1. Go to https://www.alchemy.com/faucets/base-sepolia
2. Enter your wallet address
3. Request testnet ETH (you need ~0.1 ETH)

### Get Basescan API Key (for verification)

1. Go to https://basescan.org/
2. Sign up / Log in
3. Go to: My Profile → API Keys
4. Create a new API key
5. Paste it in `.env` as `BASESCAN_API_KEY`

### Set Owner Address

In `.env`, set `INITIAL_OWNER` to your wallet address (the one that will own the contracts).

## Step 2: Verify Configuration

Run the configuration checker:

```bash
./check-config.sh
```

This will verify:
- ✅ RPC connection is working
- ✅ Private key is valid
- ✅ Wallet has sufficient balance
- ✅ API keys are configured

## Step 3: Build and Test

```bash
# Install dependencies
forge install

# Build contracts
forge build

# Run tests
forge test -vvv
```

## Step 4: Deploy

```bash
# Deploy to Base Sepolia testnet
make deploy-base-sepolia
```

## What to Expect

The deployment will:
1. Deploy EventManager (implementation + proxy)
2. Deploy Marketplace (implementation + proxy)
3. Configure contracts
4. Verify contracts on Basescan
5. Save addresses to `deployments/base-sepolia.json`

Estimated time: 2-5 minutes
Estimated cost: ~0.02-0.05 ETH (testnet)

## After Deployment

1. **Save the addresses** - They'll be in `deployments/base-sepolia.json`
2. **Verify on Basescan** - Links will be printed in the console
3. **Update frontend** - Copy addresses to your frontend `.env`

## Troubleshooting

### "Insufficient funds for gas"
- Get more testnet ETH from the faucet
- Check balance: `cast balance YOUR_ADDRESS --rpc-url $BASE_SEPOLIA_RPC_URL`

### "Invalid API key"
- Double-check your Alchemy API key in the RPC URL
- Make sure there are no extra spaces

### "Private key invalid"
- Ensure it starts with `0x`
- Should be 66 characters long (including 0x)

### "RPC not responding"
- Check your internet connection
- Verify the RPC URL is correct
- Try alternative RPC: `https://sepolia.base.org`

## Security Checklist

- [ ] Using a separate wallet for deployment (not your main wallet)
- [ ] `.env` file is in `.gitignore`
- [ ] Never commit `.env` to git
- [ ] Private key is kept secure
- [ ] Testing on testnet before mainnet

## Next Steps

After successful deployment:
1. Test creating an event
2. Test buying tickets
3. Test marketplace functionality
4. Update frontend with contract addresses
5. Deploy to mainnet when ready

## Need Help?

- Check [DEPLOYMENT.md](./DEPLOYMENT.md) for detailed guide
- Foundry docs: https://book.getfoundry.sh/
- Base docs: https://docs.base.org/
- Discord: https://discord.gg/buildonbase
