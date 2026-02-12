# ==============================================
# Makefile for Tickets Smart Contracts
# ==============================================

-include .env

.PHONY: help install build test clean deploy-sepolia deploy-base-sepolia deploy-base verify

# Default target
help:
	@echo "Available commands:"
	@echo "  make install           - Install dependencies"
	@echo "  make build             - Build contracts"
	@echo "  make test              - Run tests"
	@echo "  make test-coverage     - Run tests with coverage"
	@echo "  make clean             - Clean build artifacts"
	@echo "  make deploy-sepolia    - Deploy to Sepolia testnet"
	@echo "  make deploy-base-sepolia - Deploy to Base Sepolia testnet"
	@echo "  make deploy-base       - Deploy to Base mainnet"
	@echo "  make verify-sepolia    - Verify contracts on Sepolia"
	@echo "  make verify-base-sepolia - Verify contracts on Base Sepolia"
	@echo "  make verify-base       - Verify contracts on Base mainnet"

# Install dependencies
install:
	forge install

# Build contracts
build:
	forge build

# Run tests
test:
	forge test -vvv

# Run tests with gas report
test-gas:
	forge test --gas-report

# Run tests with coverage
test-coverage:
	forge coverage

# Clean build artifacts
clean:
	forge clean

# ==============================================
# Deployment Commands
# ==============================================

# Deploy to Sepolia
deploy-sepolia:
	@echo "Deploying to Sepolia..."
	forge script script/Deploy.s.sol:DeployScript \
		--rpc-url sepolia \
		--broadcast \
		--verify \
		-vvvv

# Deploy to Base Sepolia (Testnet)
deploy-base-sepolia:
	@echo "Deploying to Base Sepolia..."
	forge script script/Deploy.s.sol:DeployScript \
		--rpc-url base_sepolia \
		--broadcast \
		--verify \
		-vvvv

# Deploy to Base Mainnet
deploy-base:
	@echo "Deploying to Base Mainnet..."
	@echo "⚠️  WARNING: This will deploy to MAINNET and cost real ETH!"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		forge script script/Deploy.s.sol:DeployScript \
			--rpc-url base \
			--broadcast \
			--verify \
			-vvvv; \
	fi

# ==============================================
# Verification Commands (if auto-verify fails)
# ==============================================

verify-sepolia:
	@echo "Verifying contracts on Sepolia..."
	@echo "Usage: make verify-sepolia CONTRACT=<address>"
	forge verify-contract $(CONTRACT) src/EventManager.sol:EventManager \
		--chain sepolia \
		--watch

verify-base-sepolia:
	@echo "Verifying contracts on Base Sepolia..."
	@echo "Usage: make verify-base-sepolia CONTRACT=<address>"
	forge verify-contract $(CONTRACT) src/EventManager.sol:EventManager \
		--chain base_sepolia \
		--watch

verify-base:
	@echo "Verifying contracts on Base Mainnet..."
	@echo "Usage: make verify-base CONTRACT=<address>"
	forge verify-contract $(CONTRACT) src/EventManager.sol:EventManager \
		--chain base \
		--watch

# ==============================================
# Utility Commands
# ==============================================

# Format code
format:
	forge fmt

# Check formatting
format-check:
	forge fmt --check

# Run linter
lint:
	forge fmt --check

# Snapshot gas usage
snapshot:
	forge snapshot

# Update dependencies
update:
	forge update
