# Smart Contract Architecture - Web3 Ticketing Platform

## Overview

This document explains the smart contract architecture for the Web3 ticketing platform. All contracts are upgradeable via UUPS (Universal Upgradeable Proxy Standard), and **only the owner can upgrade the protocol**.

---

## Smart Contract Files in `contracts/src/`

### **1. EventManager.sol** (Main orchestrator contract)

**Purpose**: This is the heart of your application. It manages all events, primary ticket sales, and coordinates with other contracts.

**Key Responsibilities**:
- **Event Creation**: Hosts call `createEvent()` to register new events with metadata (name, date, capacity, price per ticket in USDC, max tickets per user)
- **Seat Management**: Tracks which seats are available/sold per event using mappings
- **Primary Sales**: Handles the initial ticket purchase flow (users pay USDC, receive NFT tickets)
- **Revenue Tracking**: Records how much USDC each host has collected from primary sales
- **Protocol Fees**: Collects 1% commission on all primary ticket sales for platform sustainability
- **NFT Deployment**: For each event, deploys a new `TicketNFT` contract instance

**How It Works**:
```solidity
// When a host creates an event:
1. Stores event metadata in a struct (Event)
2. Deploys a new TicketNFT contract for that event
3. Initializes seat availability mapping (all seats start available)
4. Emits EventCreated event for indexer

// When a user buys tickets:
1. Validates: event exists, seats available, user hasn't exceeded max
2. Transfers USDC from buyer to contract (using SafeERC20)
3. Calls TicketNFT.mint() for each seat purchased
4. Marks seats as unavailable
5. Calculates split: 99% to host, 1% to protocol
6. Credits balances: hostBalance[host] += 99%, protocolBalance += 1%
7. Emits TicketPurchased and ProtocolFeesCollected events
```

**Upgradeability**: Uses UUPS (Universal Upgradeable Proxy Standard) pattern from OpenZeppelin. This means:
- The logic can be upgraded by deploying a new implementation
- State (events, sales data) persists across upgrades
- **Only the owner can upgrade** via `upgradeTo()` function

---

### **2. TicketNFT.sol** (ERC721 NFT for tickets)

**Purpose**: Represents individual tickets as NFTs. Each event gets its own TicketNFT contract instance.

**Key Responsibilities**:
- **Token Standard**: Implements ERC721 (NFT standard)
- **Seat Representation**: Each tokenId corresponds to a seat number (tokenId 1 = seat 1)
- **Transfer Control**: Tickets are "soul-bound" by default (non-transferable) EXCEPT when listed on the marketplace
- **Metadata**: Stores event reference and seat number
- **IPFS Integration**: Returns IPFS URIs for NFT metadata (images + JSON)

**Metadata Storage Strategy**:
- **MVP (v1)**: Generic ticket design - one template image on IPFS for all tickets
- **Future (v2)**: Custom event images - hosts can upload unique artwork per event
- Uses `tokenURI()` function to return `ipfs://QmMetadataFolder/{tokenId}.json`

**How It Works**:
```solidity
// When EventManager mints a ticket:
1. Only EventManager or Marketplace can call mint()
2. TokenId = seat number
3. NFT is minted to the buyer's address
4. _beforeTokenTransfer hook blocks transfers unless from Marketplace

// Transfer logic:
- Normal ERC721 transfers are blocked
- Only Marketplace contract can facilitate transfers (for resales)
- This prevents scalpers from freely moving tickets around
```

**Design Decision**: We use the `_beforeTokenTransfer` hook to check if the transfer is coming from the approved Marketplace contract. This allows controlled resales while preventing free transfers.

---

### **3. Marketplace.sol** (Secondary market with royalties)

**Purpose**: Enables users to resell their tickets with a 10% commission going back to the event host. **Note: No protocol fee on resales** - only primary sales charge the 1% protocol fee.

**Key Responsibilities**:
- **Listing Management**: Users can list tickets for resale at their chosen price
- **Commission Enforcement**: Automatically calculates and distributes 10% to host, 90% to seller
- **No Protocol Fee**: Resales do NOT charge protocol fee (only primary sales do)
- **Transfer Authorization**: Temporarily allows ticket transfer during purchase
- **Listing Cancellation**: Sellers can delist their tickets

**How It Works**:
```solidity
// When a user lists a ticket:
1. Verifies user owns the ticket (NFT)
2. User approves Marketplace to transfer their NFT
3. Creates a Listing struct (tokenId, seller, price, status)
4. Emits TicketListed event

// When someone buys a listed ticket:
1. Validates listing exists and is active
2. Calculates: hostCut = price * 10% / sellerCut = price * 90%
3. Transfers USDC: hostCut to event host, sellerCut to seller
4. Transfers NFT from seller to buyer (uses Marketplace's authority)
5. Marks listing as sold
6. Emits TicketSold event
```

**Math Detail**: To avoid floating point issues, we use basis points:
- 10% commission = 1000 basis points out of 10000
- hostCut = (price * 1000) / 10000
- sellerCut = price - hostCut (safer than calculating percentage)

**Upgradeability**: Also uses UUPS proxy pattern so you can add features later (e.g., different commission rates per event). **Only the owner can upgrade**.

---

## Protocol Fee System (1% on Primary Sales)

### **Overview**

The platform charges a 1% protocol fee on all **primary ticket sales** (first-time purchases from EventManager). This fee supports platform sustainability, development, and operations. **Resales on the Marketplace do NOT incur protocol fees**.

### **Fee Distribution**

**Primary Sales (EventManager.buyTickets())**:
```
Ticket Price: 100 USDC
├─ 99 USDC (99%) → Host Balance (hostBalance[host])
└─ 1 USDC (1%)   → Protocol Balance (protocolBalance)
```

**Resales (Marketplace.buyTicket())**:
```
Resale Price: 100 USDC
├─ 90 USDC (90%) → Seller (direct transfer)
├─ 10 USDC (10%) → Original Event Host (direct transfer)
└─ 0 USDC (0%)   → Protocol (NO FEE on resales)
```

### **Implementation Details**

**State Variables**:
```solidity
address public protocolFeeRecipient;        // Address receiving protocol fees
uint256 public protocolBalance;             // Accumulated fees awaiting withdrawal
uint256 public constant PROTOCOL_FEE_BPS = 100;  // 1% in basis points (100/10000)
```

**Key Functions**:
- `withdrawProtocolFees()` - Owner withdraws accumulated protocol fees
- `setProtocolFeeRecipient(address)` - Owner updates fee recipient address
- `getProtocolBalance()` - View function returns current protocol balance

**Withdrawal Pattern**:
Uses the **Pull Payment Pattern** for security:
1. Fees accumulate in `protocolBalance` during ticket purchases
2. Owner calls `withdrawProtocolFees()` when ready to collect
3. Balance resets to 0 BEFORE transfer (reentrancy protection)
4. USDC transferred to `protocolFeeRecipient`

### **Math & Precision**

Uses **basis points** to avoid floating point errors:
```solidity
uint256 protocolFee = (totalPrice * 100) / 10000;  // 1%
uint256 hostPayment = totalPrice - protocolFee;     // 99%
```

**Why basis points?**
- No decimals needed
- Precise calculations
- Industry standard for percentages in Solidity
- Easy to audit and verify

### **Events**

Three new events track protocol fee activity:
```solidity
event ProtocolFeesCollected(uint256 indexed eventId, uint256 feeAmount);
event ProtocolFeesWithdrawn(address indexed recipient, uint256 amount);
event ProtocolFeeRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);
```

### **Security Features**

✅ **Access Control**: Only owner can withdraw fees or change recipient
✅ **CEI Pattern**: State changes before external calls (reentrancy protection)
✅ **Pull Pattern**: Funds withdrawn by protocol, not pushed automatically
✅ **Validation**: Zero address checks, balance checks before withdrawal
✅ **Separate Accounting**: Protocol and host balances tracked independently

---

### **4. interfaces/ITicketNFT.sol** (Interface for TicketNFT)

**Purpose**: Defines the contract interface that EventManager and Marketplace use to interact with TicketNFT.

**Why We Need It**:
- **Loose Coupling**: EventManager doesn't need to know TicketNFT implementation details
- **Upgradeability**: We can change TicketNFT implementation without changing EventManager
- **Testing**: Easier to create mock contracts for testing

**Contains**:
```solidity
interface ITicketNFT {
    function mint(address to, uint256 tokenId) external;
    function eventId() external view returns (uint256);
    function ownerOf(uint256 tokenId) external view returns (address);
    // ... other required functions
}
```

### **6. proxies/EventManagerProxy.sol & MarketplaceProxy.sol**

**Purpose**: UUPS proxy contracts that delegate calls to implementation contracts.

**How UUPS Works**:
```
User calls → Proxy (stores state) → delegatecall → Implementation (logic)
                ↓
        All state stored in Proxy
```

**Upgrade Flow**:
1. Deploy new implementation contract (EventManagerV2)
2. **Owner calls** `upgradeTo(newImplementationAddress)` on proxy
3. Proxy now delegates to new implementation
4. Old state preserved in proxy

**Why UUPS over Transparent Proxy**:
- Gas efficient (upgrade logic in implementation)
- Simpler deployment
- Recommended by OpenZeppelin for new projects
- **Only owner can upgrade** - enforced by `onlyOwner` modifier

---

## Contract Interaction Flow

```mermaid
sequenceDiagram
    participant Host
    participant EventManager
    participant TicketNFT
    participant User
    participant USDC
    participant Marketplace
    participant Protocol

    Note over Host,EventManager: Event Creation
    Host->>EventManager: createEvent(name, date, capacity, price)
    EventManager->>TicketNFT: deploy new TicketNFT
    EventManager->>EventManager: store event data
    
    Note over User,Protocol: Primary Purchase (1% Protocol Fee)
    User->>USDC: approve(EventManager, price)
    User->>EventManager: buyTickets(eventId, seatNumbers[])
    EventManager->>USDC: transferFrom(user, contract, price)
    EventManager->>TicketNFT: mint(user, tokenId)
    EventManager->>EventManager: credit hostBalance += 99%
    EventManager->>EventManager: credit protocolBalance += 1%
    EventManager->>Protocol: emit ProtocolFeesCollected(1%)
    
    Note over Protocol,EventManager: Protocol Fee Withdrawal
    Protocol->>EventManager: withdrawProtocolFees() [onlyOwner]
    EventManager->>USDC: transfer to protocolFeeRecipient
    
    Note over Host,EventManager: Host Revenue Withdrawal
    Host->>EventManager: withdrawHostBalance()
    EventManager->>USDC: transfer to host
    
    Note over User,Marketplace: Resale Listing
    User->>TicketNFT: approve(Marketplace, tokenId)
    User->>Marketplace: listTicket(tokenId, resalePrice)
    
    Note over User,Marketplace: Purchase from Marketplace (NO Protocol Fee)
    User->>USDC: approve(Marketplace, resalePrice)
    User->>Marketplace: buyListedTicket(listingId)
    Marketplace->>USDC: transfer 90% to seller
    Marketplace->>USDC: transfer 10% to original host
    Marketplace->>TicketNFT: transferFrom(seller, buyer, tokenId)
```

---

## Revenue Distribution Comparison

| Aspect | Primary Sale (EventManager) | Resale (Marketplace) |
|--------|----------------------------|----------------------|
| **Protocol Fee** | ✅ 1% | ❌ 0% (No protocol fee) |
| **Host/Seller** | 99% to event host | 90% to ticket seller |
| **Original Host** | N/A (is the host) | 10% royalty to original host |
| **Payment Flow** | Pull pattern (withdraw later) | Push pattern (immediate transfer) |
| **Total** | 100% | 100% |

### Example Calculations

**Primary Sale ($100 ticket)**:
```
Buyer pays: $100
├─ Host receives: $99 (withdrawable)
└─ Protocol receives: $1 (withdrawable by owner)
```

**Resale ($150 ticket)**:
```
Buyer pays: $150
├─ Seller receives: $135 (90%, immediate)
├─ Original Host receives: $15 (10%, immediate)
└─ Protocol receives: $0 (no fee on resales)
```

**Why different patterns?**
- **Primary Sales**: Use pull pattern because hosts may sell hundreds of tickets before withdrawing (gas efficient)
- **Resales**: Use push pattern for immediate settlement (better UX for sellers)

---

## Security Considerations

Each contract follows these principles:

1. **Access Control**: Only authorized addresses can call sensitive functions
   - `onlyOwner` for admin functions and **upgrades**
   - `onlyEventManager` for TicketNFT minting

2. **Reentrancy Protection**: All payment functions use `ReentrancyGuard`
   - Prevents attacker from calling back during USDC transfer

3. **Input Validation**: Every function validates inputs
   - Event dates must be in future
   - Seat numbers must be within capacity
   - Prices must be > 0

4. **Safe Token Handling**: Uses OpenZeppelin's `SafeERC20`
   - Handles tokens that don't return booleans correctly
   - Reverts on failed transfers

5. **No Hardcoded Values**: All addresses passed as constructor/initializer params
   - USDC address configurable per network
   - Supports Sepolia testnet and Base mainnet

6. **Upgrade Control**: UUPS upgradeability restricted to owner only
   - `_authorizeUpgrade()` function checks `onlyOwner`
   - No one else can upgrade the protocol

7. **Protocol Fee Security**: 1% fee collection follows best practices
   - Pull payment pattern prevents reentrancy attacks
   - CEI (Checks-Effects-Interactions) pattern in all payment flows
   - Separate balance accounting (host vs protocol)
   - Only owner can withdraw protocol fees or change recipient
   - Zero address validation on recipient updates

---

## File Dependencies

```
EventManager.sol
├── imports ITicketNFT
├── imports SafeERC20 (OpenZeppelin)
├── imports UUPSUpgradeable (OpenZeppelin)
├── imports OwnableUpgradeable (OpenZeppelin)
├── manages protocol fee collection (1% on primary sales)
├── tracks separate balances: hostBalance & protocolBalance
└── emits events: ProtocolFeesCollected, ProtocolFeesWithdrawn, ProtocolFeeRecipientUpdated

TicketNFT.sol
├── imports ERC721 (OpenZeppelin)
└── stores eventManagerAddress for access control

Marketplace.sol
├── imports ITicketNFT
├── imports SafeERC20
├── imports UUPSUpgradeable
├── imports ReentrancyGuardUpgradeable
└── emits events from Events.sol
```

---

## NFT Metadata & IPFS Implementation

### MVP Approach (v1): Generic Ticket Design

**Strategy**: Use one generic ticket image template for all tickets, with dynamic metadata per seat.

**Setup Steps**:
1. Design one generic ticket image (PNG/SVG)
2. Upload to IPFS via NFT.Storage or Pinata → get image CID
3. Pre-generate metadata JSON files for seats 1-1000:

```json
{
  "name": "Event Ticket - Seat #42",
  "description": "Ticket for [Event Name] on [Date]",
  "image": "ipfs://QmGenericTicketImage123...",
  "attributes": [
    {"trait_type": "Event ID", "value": "1"},
    {"trait_type": "Seat Number", "value": "42"},
    {"trait_type": "Event Date", "value": "1706140800"}
  ]
}
```

4. Upload entire metadata folder to IPFS → get folder CID
5. Set `baseURI = "ipfs://QmMetadataFolder/"`
6. TicketNFT returns `tokenURI(42)` → `"ipfs://QmMetadataFolder/42.json"`

**Smart Contract Changes**:
```solidity
// In TicketNFT.sol
string private _baseTokenURI;

function tokenURI(uint256 tokenId) public view override returns (string memory) {
    require(_exists(tokenId), "Token does not exist");
    return string(abi.encodePacked(_baseTokenURI, tokenId.toString(), ".json"));
}
```

**Pros**: Fast to implement, no dynamic generation, one-time IPFS upload

**Implementation Time**: 1-2 hours (design image + upload to IPFS)

---

### Future Upgrade (v2): Custom Event Images

**Strategy**: Let hosts upload custom artwork when creating events.

**Changes Required**:
1. **Frontend**: Add image upload input to create event form
2. **Backend/Frontend**: Pin uploaded image to IPFS, get CID
3. **EventManager.sol**: Store image CID in Event struct
```solidity
struct Event {
    // ... existing fields
    string customImageCID; // "QmCustomEventImage456..."
}
```
4. **Metadata Generation**: When ticket is minted, generate JSON with event's custom image
5. **Dynamic IPFS**: Either pin on-the-fly or use backend service to generate/pin JSON

**Smart Contract Upgrade**:
```solidity
// In EventManager.sol (after upgrade)
function createEvent(..., string memory _imageCID) { ... }

// In TicketNFT.sol (after upgrade)
function tokenURI(uint256 tokenId) public view override returns (string memory) {
    // Fetch event's custom image from EventManager
    // Generate dynamic metadata URI
}
```

**Implementation Time**: 3-4 days (upload flow, IPFS service, dynamic metadata)

---

## Development Roadmap

Building the contracts step by step (40-50 lines per step):

**Step 1**: ✅ Setup Foundry project structure
**Step 2**: ✅ Create the basic TicketNFT contract with IPFS metadata support
**Step 3**: ✅ Add transfer restrictions to TicketNFT
**Step 4**: ✅ Create EventManager - Part 1 (event creation logic)
**Step 5**: ✅ Create EventManager - Part 2 (ticket buying logic)
**Step 6**: ✅ Create Marketplace - Part 1 (listing logic)
**Step 7**: ✅ Create Marketplace - Part 2 (purchase logic with commission)
**Step 8**: ✅ Setup UUPS proxies
**Step 9**: ✅ **Protocol Fee Implementation** (1% on primary sales, withdrawal functions)
**Step 10**: 🔄 Setup IPFS metadata (design generic ticket, generate JSONs, upload to IPFS)
**Step 11**: 🔄 Write deployment scripts
**Step 12**: ✅ Write comprehensive tests (128 tests passing)

### Current Status

**Completed**:
- Core contracts: EventManager, TicketNFT, Marketplace
- UUPS upgradeability pattern
- Protocol fee system (1% on primary sales only)
- Comprehensive test suite (75 EventManager + 53 Marketplace tests)
- Security patterns: CEI, Pull payments, Access control

**In Progress**:
- IPFS metadata setup
- Deployment scripts for testnet/mainnet

Each step has been implemented incrementally with detailed explanations.

---

## IPFS Tools & Services

**Recommended Services** (both have free tiers):
- **NFT.Storage** - Free, optimized for NFTs, backed by Filecoin
- **Pinata** - Generous free tier, good UI, reliable

**Tools Needed**:
- Node.js script to generate metadata JSONs
- IPFS pinning service API key
- Generic ticket image design (can use Figma, Canva, or simple design)

---

## Deployment Checklist

### Prerequisites

Before deploying to testnet/mainnet, ensure you have:

1. **USDC Token Address** for the target network:
   - Sepolia testnet: `0x...` (get from Chainlink faucet)
   - Base mainnet: `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`

2. **Protocol Fee Recipient Address**:
   - Should be a secure multisig or treasury address
   - Will receive 1% of all primary ticket sales
   - Can be updated later via `setProtocolFeeRecipient()`

3. **IPFS Base URI**:
   - Upload generic ticket metadata to IPFS
   - Get base URI: `ipfs://QmYourCID/`

### Deployment Order

```bash
# 1. Deploy EventManager implementation
forge create EventManager

# 2. Deploy EventManager proxy with initialize()
# Parameters: USDC address, marketplace address (temp), baseURI, protocolFeeRecipient
cast send <ProxyFactory> "deployEventManager(address,address,string,address)"

# 3. Deploy Marketplace implementation
forge create Marketplace

# 4. Deploy Marketplace proxy with initialize()
# Parameters: USDC address, EventManager proxy address
cast send <ProxyFactory> "deployMarketplace(address,address)"

# 5. Update EventManager's marketplace address
cast send <EventManagerProxy> "updateMarketplace(address)" <MarketplaceProxy>
```

### Post-Deployment Verification

Verify that:
- ✅ EventManager.protocolFeeRecipient() returns correct address
- ✅ EventManager.PROTOCOL_FEE_BPS() returns 100 (1%)
- ✅ EventManager.getProtocolBalance() returns 0
- ✅ Only owner can call withdrawProtocolFees()
- ✅ Only owner can call setProtocolFeeRecipient()
- ✅ Test event creation and ticket purchase
- ✅ Verify 99%/1% split in test purchase
- ✅ Test protocol fee withdrawal

### Important Notes

⚠️ **Protocol Fee Recipient**:
- This address will receive all protocol fees (1% of primary sales)
- Use a secure multisig wallet for mainnet
- Can be changed later by owner

⚠️ **Owner Responsibilities**:
- Only owner can upgrade contracts (UUPS pattern)
- Only owner can withdraw protocol fees
- Only owner can change protocol fee recipient
- Consider using Gnosis Safe multisig for mainnet

⚠️ **Gas Considerations**:
- Primary ticket purchases cost ~10-15k gas more than before (fee calculation)
- Protocol fee withdrawal is a simple transfer (~30k gas)
- Host withdrawals unchanged (~25k gas)
