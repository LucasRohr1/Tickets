# Tickets Smart Contracts

Web3 ticketing platform built on Base blockchain with NFT tickets and secondary marketplace.

## Architecture

### Core Contracts

1. **EventManager.sol** (UUPS Upgradeable)
   - Creates and manages events
   - Handles primary ticket sales
   - Tracks revenue per event
   - Supports multiple payment tokens (ETH, USDC)

2. **TicketNFT.sol** (ERC721)
   - NFT representation of tickets
   - Soul-bound by default (non-transferable)
   - Only transferable via authorized Marketplace
   - Metadata stored on IPFS

3. **Marketplace.sol** (UUPS Upgradeable)
   - Secondary market for ticket resales
   - 10% royalty to original event host
   - Automated payment distribution
   - Listing management (create, cancel, buy)

## Features

- ✅ **UUPS Upgradeable Pattern** - EventManager and Marketplace can be upgraded
- ✅ **Multi-token Support** - Accept ETH or ERC20 tokens (USDC)
- ✅ **Soul-bound Tickets** - Prevent unauthorized transfers
- ✅ **Royalty System** - 10% commission on secondary sales
- ✅ **Gas Optimized** - Efficient storage and operations
- ✅ **Security Focused** - CEI pattern, custom errors, extensive testing

## Quick Start

### Install Dependencies

```bash
forge install
```

### Build

```bash
forge build
```

### Test

```bash
forge test -vvv
```

### Deploy

See [DEPLOYMENT.md](./DEPLOYMENT.md) for detailed deployment instructions.

```bash
# Deploy to Base Sepolia testnet
make deploy-base-sepolia

# Deploy to Base mainnet
make deploy-base
```

## Project Structure

```
contracts/
├── src/
│   ├── EventManager.sol       # Main event orchestrator
│   ├── TicketNFT.sol          # ERC721 ticket NFTs
│   ├── Marketplace.sol        # Secondary marketplace
│   └── interfaces/            # Contract interfaces
├── test/
│   └── unit/                  # Unit tests
├── script/                    # Deployment scripts
├── foundry.toml               # Foundry configuration
├── .env.example               # Environment template
└── DEPLOYMENT.md              # Deployment guide
```

## Testing

### Run All Tests

```bash
forge test -vvv
```

### Run Specific Test

```bash
forge test --match-test testCreateEvent -vvv
```

### Gas Report

```bash
forge test --gas-report
```

### Coverage

```bash
forge coverage
```

## Configuration

### Environment Variables

Copy `.env.example` to `.env` and configure:

```bash
cp .env.example .env
```

Required:
- `BASE_SEPOLIA_RPC_URL` - RPC endpoint (Alchemy/Infura)
- `DEPLOYER_PRIVATE_KEY` - Deployer wallet private key
- `BASESCAN_API_KEY` - For contract verification

See [DEPLOYMENT.md](./DEPLOYMENT.md) for detailed setup.

## Security

### Patterns Used

- **UUPS Proxy Pattern** - Upgradeable contracts with minimal gas overhead
- **CEI Pattern** - Checks-Effects-Interactions to prevent reentrancy
- **Custom Errors** - Gas-efficient error handling
- **Access Control** - Ownable pattern for admin functions
- **SafeERC20** - Safe token transfers

### Audits

⚠️ **Not audited yet** - Do not use in production without proper audit.

## License

MIT

## Resources

- [Foundry Documentation](https://book.getfoundry.sh/)
- [OpenZeppelin Contracts](https://docs.openzeppelin.com/contracts/)
- [Base Documentation](https://docs.base.org/)
- [UUPS Proxy Pattern](https://eips.ethereum.org/EIPS/eip-1822)
