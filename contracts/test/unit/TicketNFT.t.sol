// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {TicketNFT} from "../../src/TicketNFT.sol";

contract TicketNFTTest is Test {
    TicketNFT public ticketNFT;
    
    // Test addresses
    address public eventManager = makeAddr("eventManager");
    address public marketplace = makeAddr("marketplace");
    address public owner = makeAddr("owner");
    
    // Reusable test addresses
    address public buyer;
    address public buyer2;
    address public attacker;
    
    // Test parameters
    string public constant NAME = "Rock Concert Tickets";
    string public constant SYMBOL = "ROCK01";
    uint256 public constant EVENT_ID = 1;
    string public constant BASE_URI = "ipfs://QmTest123/";
    string public constant EVENT_NAME = "Rock Concert 2026";

    // Event declarations
    event MarketplaceUpdated(address indexed oldMarketplace, address indexed newMarketplace);

    function setUp() public {
        // Initialize reusable addresses
        buyer = makeAddr("buyer");
        buyer2 = makeAddr("buyer2");
        attacker = makeAddr("attacker");
        
        // Deploy TicketNFT with valid parameters
        vm.prank(owner);
        ticketNFT = new TicketNFT(
            NAME,
            SYMBOL,
            eventManager,
            marketplace,
            EVENT_ID,
            BASE_URI,
            EVENT_NAME
        );
    }

    // ============================================
    // HELPER FUNCTIONS
    // ============================================

    /// @dev Helper to mint as EventManager without repetition
    function _mintAsEventManager(address to, uint256 tokenId) internal {
        vm.prank(eventManager);
        ticketNFT.mint(to, tokenId);
    }

    /// @dev Helper to deploy TicketNFT with custom parameters
    function _deployTicketNFT(
        address _eventManager,
        address _marketplace,
        string memory _baseUri
    ) internal returns (TicketNFT) {
        return new TicketNFT(
            NAME,
            SYMBOL,
            _eventManager,
            _marketplace,
            EVENT_ID,
            _baseUri,
            EVENT_NAME
        );
    }

    // ============================================
    // CONSTRUCTOR TESTS
    // ============================================

    function test_Constructor_SetsAllStateVariablesCorrectly() public view {
        // Check ERC721 properties
        assertEq(ticketNFT.name(), NAME, "Name not set correctly");
        assertEq(ticketNFT.symbol(), SYMBOL, "Symbol not set correctly");
        
        // Check immutable variables
        assertEq(ticketNFT.EVENT_MANAGER(), eventManager, "EventManager not set correctly");
        assertEq(ticketNFT.EVENT_ID(), EVENT_ID, "Event ID not set correctly");
        
        // Check mutable state variables
        assertEq(ticketNFT.marketplace(), marketplace, "Marketplace not set correctly");
        assertEq(ticketNFT.eventName(), EVENT_NAME, "Event name not set correctly");
        assertEq(ticketNFT.getBaseURI(), BASE_URI, "Base URI not set correctly");
        
        // Check owner is set correctly (Ownable)
        assertEq(ticketNFT.owner(), owner, "Owner not set correctly");
        
        // Check initial supply is 0
        assertEq(ticketNFT.totalSupply(), 0, "Initial supply should be 0");
    }

    function test_Constructor_RevertsWhenEventManagerIsZeroAddress() public {
        vm.expectRevert("Invalid EventManager address");
        _deployTicketNFT(address(0), marketplace, BASE_URI);
    }

    function test_Constructor_RevertsWhenMarketplaceIsZeroAddress() public {
        vm.expectRevert("Invalid Marketplace address");
        _deployTicketNFT(eventManager, address(0), BASE_URI);
    }

    function test_Constructor_RevertsWhenBaseURIIsEmpty() public {
        vm.expectRevert("Base URI cannot be empty");
        _deployTicketNFT(eventManager, marketplace, "");
    }

    // ============================================
    // MINT FUNCTION TESTS
    // ============================================

    function test_Mint_SuccessfullyMintsTicketToUser() public {
        
        uint256 tokenId = 1;
        
        vm.prank(eventManager);
        vm.expectEmit(true, true, false, false);
        emit TicketMinted(buyer, tokenId);
        ticketNFT.mint(buyer, tokenId);
        
        // Post-state checks
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Buyer should own the ticket");
        assertEq(ticketNFT.balanceOf(buyer), 1, "Buyer should have 1 ticket");
        assertEq(ticketNFT.totalSupply(), 1, "Total supply should be 1");
    }

    function test_Mint_RevertsWhenCallerIsNotEventManager() public {
        uint256 tokenId = 1;
        
        // Attempt to mint as non-EventManager
        vm.prank(attacker);
        vm.expectRevert("Only EventManager can call this");
        ticketNFT.mint(buyer, tokenId);
    }

    function test_Mint_RevertsWhenRecipientIsZeroAddress() public {
        uint256 tokenId = 1;
        
        // Attempt to mint to address(0)
        vm.prank(eventManager);
        vm.expectRevert(); // OpenZeppelin's ERC721InvalidReceiver error
        ticketNFT.mint(address(0), tokenId);
    }

    function test_Mint_RevertsWhenTokenIdAlreadyExists() public {
        uint256 tokenId = 1;
        
        // First mint succeeds
        _mintAsEventManager(buyer, tokenId);
        
        // Second mint of same tokenId fails
        vm.prank(eventManager);
        vm.expectRevert(); // OpenZeppelin's ERC721InvalidSender error
        ticketNFT.mint(buyer2, tokenId);
        
        // Verify only 1 ticket was minted
        assertEq(ticketNFT.totalSupply(), 1, "Only 1 ticket should exist");
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Original owner should still own the ticket");
    }

    function test_Mint_IncrementsTotalSupplyCorrectly() public {
        address alice = makeAddr("alice");
        address bob = makeAddr("bob");
        address charlie = makeAddr("charlie");
        
        // First mint
        _mintAsEventManager(alice, 1);
        assertEq(ticketNFT.totalSupply(), 1, "Supply should be 1 after first mint");
        
        // Second mint
        _mintAsEventManager(bob, 2);
        assertEq(ticketNFT.totalSupply(), 2, "Supply should be 2 after second mint");
        
        // Third mint
        _mintAsEventManager(charlie, 3);
        assertEq(ticketNFT.totalSupply(), 3, "Supply should be 3 after third mint");
    }

    function test_Mint_EmitsTicketMintedEventWithCorrectParameters() public {
        uint256 tokenId = 42;
        
        // Setup expectation: check all indexed parameters (keeping inline due to vm.expectEmit)
        vm.expectEmit(true, true, false, true);
        emit TicketMinted(buyer, tokenId);
        
        // Execute mint
        vm.prank(eventManager);
        ticketNFT.mint(buyer, tokenId);
        
        // If we reach here, the event was emitted correctly
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Buyer should own the token");
    }

    // Event declaration for testing
    event TicketMinted(address indexed to, uint256 indexed tokenId);

    // ============================================
    // _checkMarketplace() INDIRECT TESTS
    // ============================================

    function test_CheckMarketplace_AllowsMarketplaceToTransferTickets() public 
    {
        uint256 tokenId = 1;

        // Setup: Mint ticket to buyer
        _mintAsEventManager(buyer, tokenId);
        
        // Buyer approves marketplace to transfer the ticket
        vm.prank(buyer);
        ticketNFT.approve(marketplace, tokenId);
        
        // Marketplace transfers ticket to buyer2
        vm.prank(marketplace);
        ticketNFT.transferFrom(buyer, buyer2, tokenId);
        
        // Verify transfer succeeded
        assertEq(ticketNFT.ownerOf(tokenId), buyer2, "Marketplace should be able to transfer");
        assertEq(ticketNFT.balanceOf(buyer), 0, "Buyer should have 0 tickets");
        assertEq(ticketNFT.balanceOf(buyer2), 1, "Buyer2 should have 1 ticket");
    }

    function test_CheckMarketplace_RevertsWhenOwnerTriesToTransfer() public {
        uint256 tokenId = 1;
        
        // Setup: Mint ticket to buyer
        _mintAsEventManager(buyer, tokenId);
        
        // Owner tries to transfer their own ticket
        vm.prank(buyer);
        vm.expectRevert("Tickets are soul-bound: only transferable via Marketplace");
        ticketNFT.transferFrom(buyer, buyer2, tokenId);
        
        // Verify ticket wasn't transferred
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Ticket should still belong to buyer");
    }

    function test_CheckMarketplace_RevertsWhenApprovedAddressTriesToTransfer() public {
        uint256 tokenId = 1;
        
        // Setup: Mint ticket to buyer and approve attacker
        _mintAsEventManager(buyer, tokenId);
        vm.prank(buyer);
        ticketNFT.approve(attacker, tokenId);
        
        // Approved address tries to transfer
        vm.prank(attacker);
        vm.expectRevert("Tickets are soul-bound: only transferable via Marketplace");
        ticketNFT.transferFrom(buyer, buyer2, tokenId);
        
        // Verify ticket wasn't transferred
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Ticket should still belong to buyer");
    }

    function test_CheckMarketplace_RevertsWhenRandomAttackerTriesToTransfer() public {
        uint256 tokenId = 1;
        
        // Setup: Mint ticket to buyer
        _mintAsEventManager(buyer, tokenId);
        
        // Random attacker tries to transfer (without approval)
        vm.prank(attacker);
        vm.expectRevert(); // Will revert with OpenZeppelin's unauthorized error first
        ticketNFT.transferFrom(buyer, attacker, tokenId);
        
        // Verify ticket wasn't transferred
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Ticket should still belong to buyer");
    }

        // ============================================
    // updateMarketplace() TESTS
    // ============================================

    function test_UpdateMarketplace_OwnerCanUpdateMarketplaceAddress() public {
        address newMarketplace = makeAddr("newMarketplace");
        
        // Owner updates marketplace
        vm.prank(owner);
        vm.expectEmit(true, true, false, false);
        emit MarketplaceUpdated(marketplace, newMarketplace);
        ticketNFT.updateMarketplace(newMarketplace);
        
        // Verify marketplace was updated
        assertEq(ticketNFT.marketplace(), newMarketplace, "Marketplace should be updated");
    }

    function test_UpdateMarketplace_RevertsWhenAddressIsZero() public {
        // Owner tries to set marketplace to address(0)
        vm.prank(owner);
        vm.expectRevert("Invalid marketplace address");
        ticketNFT.updateMarketplace(address(0));
        
        // Verify marketplace wasn't changed
        assertEq(ticketNFT.marketplace(), marketplace, "Marketplace should remain unchanged");
    }

    function test_UpdateMarketplace_RevertsWhenNonOwnerCalls() public {
        address newMarketplace = makeAddr("newMarketplace");
        
        // Non-owner tries to update
        vm.prank(attacker);
        vm.expectRevert(); // OwnableUnauthorizedAccount error
        ticketNFT.updateMarketplace(newMarketplace);
    }

    // ============================================
    // tokenURI() TESTS
    // ============================================

    function test_TokenURI_ReturnsCorrectURIForExistingToken() public {
        uint256 tokenId = 1;
        
        // Setup: Mint ticket
        _mintAsEventManager(buyer, tokenId);
        
        // Get token URI
        string memory uri = ticketNFT.tokenURI(tokenId);
        
        // Expected URI: "ipfs://QmTest123/1.json"
        string memory expectedURI = string(abi.encodePacked(BASE_URI, "1", ".json"));
        
        // Verify URI is correct
        assertEq(uri, expectedURI, "Token URI should match expected format");
        assertEq(uri, "ipfs://QmTest123/1.json", "Token URI should be complete IPFS link");
    }

    function test_TokenURI_RevertsWhenTokenDoesNotExist() public {
        uint256 nonExistentTokenId = 999;
        
        // Attempt to get URI for non-existent token
        vm.expectRevert(); // OpenZeppelin's ERC721NonexistentToken error
        ticketNFT.tokenURI(nonExistentTokenId);
    }

    function test_TokenURI_WorksWithDifferentTokenIds() public {
        // Mint multiple tickets with different IDs
        _mintAsEventManager(buyer, 1);
        _mintAsEventManager(buyer, 42);
        _mintAsEventManager(buyer, 100);
        
        // Verify each has correct URI
        assertEq(ticketNFT.tokenURI(1), "ipfs://QmTest123/1.json", "Token 1 URI incorrect");
        assertEq(ticketNFT.tokenURI(42), "ipfs://QmTest123/42.json", "Token 42 URI incorrect");
        assertEq(ticketNFT.tokenURI(100), "ipfs://QmTest123/100.json", "Token 100 URI incorrect");
    }

    function test_TokenURI_UpdatesAfterBaseURIChange() public {
        uint256 tokenId = 1;
        
        // Mint ticket with original base URI
        _mintAsEventManager(buyer, tokenId);
        string memory originalURI = ticketNFT.tokenURI(tokenId);
        assertEq(originalURI, "ipfs://QmTest123/1.json", "Original URI incorrect");
        
        // Owner updates base URI
        string memory newBaseURI = "ipfs://QmNewCID456/";
        vm.prank(owner);
        ticketNFT.setBaseURI(newBaseURI);
        
        // Verify tokenURI reflects the new base URI
        string memory updatedURI = ticketNFT.tokenURI(tokenId);
        assertEq(updatedURI, "ipfs://QmNewCID456/1.json", "Updated URI should use new base URI");
    }

    // ============================================
    // get/ set BaseURI() TESTS
    // ============================================

    function test_GetBaseURI_ReturnsCorrectBaseURI() public view {
        // Verify getter returns the base URI set in constructor
        string memory baseURI = ticketNFT.getBaseURI();
        assertEq(baseURI, BASE_URI, "getBaseURI should return correct base URI");
        assertEq(baseURI, "ipfs://QmTest123/", "Base URI should match constructor value");
    }

    function test_GetBaseURI_ReflectsUpdates() public {
        // Verify initial base URI
        assertEq(ticketNFT.getBaseURI(), BASE_URI, "Initial base URI should be correct");
        
        // Owner updates base URI
        string memory newBaseURI = "ipfs://QmUpdated789/";
        vm.prank(owner);
        ticketNFT.setBaseURI(newBaseURI);
        
        // Verify getter reflects the update
        assertEq(ticketNFT.getBaseURI(), newBaseURI, "getBaseURI should return updated base URI");
    }

    function test_SetBaseURI_RevertsWhenNonOwnerCalls() public {
        string memory newURI = "ipfs://QmNew/";
        
        // Non-owner tries to update
        vm.prank(attacker);
        vm.expectRevert(); // OwnableUnauthorizedAccount error
        ticketNFT.setBaseURI(newURI);
    }

    // ============================================
    // burn() TESTS
    // ============================================

    function test_Burn_OwnerCanBurnTheirOwnTicket() public {
        uint256 tokenId = 1;
        
        // Setup: Mint ticket to buyer
        _mintAsEventManager(buyer, tokenId);
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Buyer should own the ticket");
        assertEq(ticketNFT.balanceOf(buyer), 1, "Buyer should have 1 ticket");
        
        // Buyer burns their own ticket
        vm.prank(buyer);
        vm.expectEmit(true, true, false, false);
        emit TicketBurned(tokenId, buyer);
        ticketNFT.burn(tokenId);
        
        // Verify ticket no longer exists
        vm.expectRevert(); // ownerOf reverts for burned tokens
        ticketNFT.ownerOf(tokenId);
        assertEq(ticketNFT.balanceOf(buyer), 0, "Buyer should have 0 tickets after burn");
    }

    function test_Burn_RevertsWhenNonOwnerTriesToBurn() public {
        uint256 tokenId = 1;
        
        // Setup: Mint ticket to buyer
        _mintAsEventManager(buyer, tokenId);
        
        // Attacker tries to burn buyer's ticket
        vm.prank(attacker);
        vm.expectRevert("Only ticket owner can burn");
        ticketNFT.burn(tokenId);
        
        // Verify ticket still exists and belongs to buyer
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Ticket should still belong to buyer");
    }

    function test_Burn_RevertsWhenBurningNonExistentToken() public {
        uint256 nonExistentTokenId = 999;
        
        // Attempt to burn non-existent token
        vm.prank(buyer);
        vm.expectRevert(); // ownerOf reverts, triggering the burn revert
        ticketNFT.burn(nonExistentTokenId);
    }

    function test_Burn_TotalSupplyDecrementsAfterBurn() public {
        // Mint 3 tickets
        _mintAsEventManager(buyer, 1);
        _mintAsEventManager(buyer2, 2);
        _mintAsEventManager(attacker, 3);
        
        assertEq(ticketNFT.totalSupply(), 3, "Total supply should be 3 after minting");
        
        // Buyer burns their ticket
        vm.prank(buyer);
        ticketNFT.burn(1);
        
        // Total supply decrements (tracks circulating supply)
        assertEq(ticketNFT.totalSupply(), 2, "Total supply should be 2 after burn");
        
        // Balance also decrements correctly
        assertEq(ticketNFT.balanceOf(buyer), 0, "Buyer balance should be 0 after burn");
        assertEq(ticketNFT.balanceOf(buyer2), 1, "Buyer2 should still have 1 ticket");
    }

    // Event declaration for burn testing
    event TicketBurned(uint256 indexed tokenId, address indexed owner);

    // ============================================
    // totalSupply() TESTS
    // ============================================

    function test_TotalSupply_StartsAtZero() public view {
        // Verify initial supply is 0
        assertEq(ticketNFT.totalSupply(), 0, "Total supply should start at 0");
    }

    function test_TotalSupply_TracksMintsAndBurns() public {
        // Initial supply is 0
        assertEq(ticketNFT.totalSupply(), 0, "Initial supply should be 0");
        
        // Mint 5 tickets
        _mintAsEventManager(buyer, 1);
        assertEq(ticketNFT.totalSupply(), 1, "Supply should be 1 after first mint");
        
        _mintAsEventManager(buyer, 2);
        _mintAsEventManager(buyer2, 3);
        _mintAsEventManager(attacker, 4);
        _mintAsEventManager(attacker, 5);
        assertEq(ticketNFT.totalSupply(), 5, "Supply should be 5 after 5 mints");
        
        // Burn 2 tickets - supply DECREASES (tracks circulating supply)
        vm.prank(buyer);
        ticketNFT.burn(1);
        assertEq(ticketNFT.totalSupply(), 4, "Supply should be 4 after first burn");
        
        vm.prank(buyer);
        ticketNFT.burn(2);
        assertEq(ticketNFT.totalSupply(), 3, "Supply should be 3 after second burn");
        
        // Mint another - supply should increment
        _mintAsEventManager(buyer, 6);
        assertEq(ticketNFT.totalSupply(), 4, "Supply should be 4 after new mint");
    }
}