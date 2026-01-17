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
5. Credits USDC to host's withdrawable balance
6. Emits TicketPurchased event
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

**Purpose**: Enables users to resell their tickets with a 10% commission going back to the event host.

**Key Responsibilities**:
- **Listing Management**: Users can list tickets for resale at their chosen price
- **Commission Enforcement**: Automatically calculates and distributes 10% to host, 90% to seller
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

---

### **5. libraries/Events.sol** (Event definitions)

**Purpose**: Centralized location for all event emissions. This is a Solidity library that defines events used across contracts.

**Why Separate File**:
- **Organization**: Cleaner code, easy to find all events
- **Indexing**: Rindexer will reference these events for Postgres indexing
- **Consistency**: Ensures same event structure across contracts

**Contains**:
```solidity
library TicketingEvents {
    event EventCreated(uint256 indexed eventId, address indexed host, ...);
    event TicketPurchased(uint256 indexed eventId, address indexed buyer, ...);
    event TicketListed(uint256 indexed tokenId, address indexed seller, ...);
    event TicketSold(uint256 indexed listingId, address indexed buyer, ...);
}
```

---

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

    Note over Host,EventManager: Event Creation
    Host->>EventManager: createEvent(name, date, capacity, price)
    EventManager->>TicketNFT: deploy new TicketNFT
    EventManager->>EventManager: store event data
    
    Note over User,USDC: Primary Purchase
    User->>USDC: approve(EventManager, price)
    User->>EventManager: buyTickets(eventId, seatNumbers[])
    EventManager->>USDC: transferFrom(user, contract, price)
    EventManager->>TicketNFT: mint(user, tokenId)
    EventManager->>EventManager: credit host balance
    
    Note over User,Marketplace: Resale
    User->>TicketNFT: approve(Marketplace, tokenId)
    User->>Marketplace: listTicket(tokenId, resalePrice)
    
    Note over User,Marketplace: Purchase from Marketplace
    User->>USDC: approve(Marketplace, resalePrice)
    User->>Marketplace: buyListedTicket(listingId)
    Marketplace->>USDC: transfer 90% to seller
    Marketplace->>USDC: transfer 10% to host
    Marketplace->>TicketNFT: transferFrom(seller, buyer, tokenId)
```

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

---

## File Dependencies

```
EventManager.sol
├── imports ITicketNFT
├── imports SafeERC20 (OpenZeppelin)
├── imports UUPSUpgradeable (OpenZeppelin)
├── imports ReentrancyGuardUpgradeable
└── emits events from Events.sol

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

**Step 1**: Setup Foundry project structure
**Step 2**: Create the basic TicketNFT contract with IPFS metadata support
**Step 3**: Add transfer restrictions to TicketNFT
**Step 4**: Create EventManager - Part 1 (event creation logic)
**Step 5**: Create EventManager - Part 2 (ticket buying logic)
**Step 6**: Create Marketplace - Part 1 (listing logic)
**Step 7**: Create Marketplace - Part 2 (purchase logic with commission)
**Step 8**: Setup UUPS proxies
**Step 9**: Setup IPFS metadata (design generic ticket, generate JSONs, upload to IPFS)
**Step 10**: Write deployment scripts
**Step 11**: Write tests for each contract

Each step will be implemented incrementally with explanations before proceeding.

---

## IPFS Tools & Services

**Recommended Services** (both have free tiers):
- **NFT.Storage** - Free, optimized for NFTs, backed by Filecoin
- **Pinata** - Generous free tier, good UI, reliable

**Tools Needed**:
- Node.js script to generate metadata JSONs
- IPFS pinning service API key
- Generic ticket image design (can use Figma, Canva, or simple design)
