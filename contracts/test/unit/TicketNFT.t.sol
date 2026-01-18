// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {TicketNFT} from "../../src/TicketNFT.sol";
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";


contract TicketNFTTest is Test {
    TicketNFT public ticketNFT;
    
    // Test addresses
    address public eventManager = makeAddr("eventManager");
    address public marketplace = makeAddr("marketplace");
    address public owner = makeAddr("owner");
    
    // Test parameters
    string public constant NAME = "Rock Concert Tickets";
    string public constant SYMBOL = "ROCK01";
    uint256 public constant EVENT_ID = 1;
    string public constant BASE_URI = "ipfs://QmTest123/";
    string public constant EVENT_NAME = "Rock Concert 2026";

    function setUp() public {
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
        new TicketNFT(
            NAME,
            SYMBOL,
            address(0), // Invalid EventManager
            marketplace,
            EVENT_ID,
            BASE_URI,
            EVENT_NAME
        );
    }

    function test_Constructor_RevertsWhenMarketplaceIsZeroAddress() public {
        vm.expectRevert("Invalid Marketplace address");
        new TicketNFT(
            NAME,
            SYMBOL,
            eventManager,
            address(0), // Invalid Marketplace
            EVENT_ID,
            BASE_URI,
            EVENT_NAME
        );
    }

    function test_Constructor_RevertsWhenBaseURIIsEmpty() public {
        vm.expectRevert("Base URI cannot be empty");
        new TicketNFT(
            NAME,
            SYMBOL,
            eventManager,
            marketplace,
            EVENT_ID,
            "", // Empty Base URI
            EVENT_NAME
        );
    }

    // ============================================
    // MINT FUNCTION TESTS
    // ============================================

    function test_Mint_SuccessfullyMintsTicketToUser() public {
        address buyer = makeAddr("buyer");
        uint256 tokenId = 1;
        
        // Pre-state checks
        assertEq(ticketNFT.totalSupply(), 0, "Initial supply should be 0");
        assertEq(ticketNFT.balanceOf(buyer), 0, "Buyer should have 0 tickets initially");
        
        // Mint as EventManager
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
        address buyer = makeAddr("buyer");
        address attacker = makeAddr("attacker");
        uint256 tokenId = 1;
        
        // Attempt to mint as non-EventManager
        vm.prank(attacker);
        vm.expectRevert("Only EventManager can call this");
        ticketNFT.mint(buyer, tokenId);
        
        // Verify nothing was minted
        assertEq(ticketNFT.totalSupply(), 0, "No tickets should be minted");
    }

    function test_Mint_RevertsWhenRecipientIsZeroAddress() public {
        uint256 tokenId = 1;
        
        // Attempt to mint to address(0)
        vm.prank(eventManager);
        vm.expectRevert(); // OpenZeppelin's ERC721InvalidReceiver error
        ticketNFT.mint(address(0), tokenId);
        
        // Verify nothing was minted
        assertEq(ticketNFT.totalSupply(), 0, "No tickets should be minted");
    }

    function test_Mint_RevertsWhenTokenIdAlreadyExists() public {
        address buyer1 = makeAddr("buyer1");
        address buyer2 = makeAddr("buyer2");
        uint256 tokenId = 1;
        
        // First mint succeeds
        vm.prank(eventManager);
        ticketNFT.mint(buyer1, tokenId);
        
        // Second mint of same tokenId fails
        vm.prank(eventManager);
        vm.expectRevert(); // OpenZeppelin's ERC721InvalidSender error
        ticketNFT.mint(buyer2, tokenId);
        
        // Verify only 1 ticket was minted
        assertEq(ticketNFT.totalSupply(), 1, "Only 1 ticket should exist");
        assertEq(ticketNFT.ownerOf(tokenId), buyer1, "Original owner should still own the ticket");
    }

    function test_Mint_IncrementsTotalSupplyCorrectly() public {
        address buyer1 = makeAddr("buyer1");
        address buyer2 = makeAddr("buyer2");
        address buyer3 = makeAddr("buyer3");
        
        // Initial state
        assertEq(ticketNFT.totalSupply(), 0, "Initial supply should be 0");
        
        // First mint
        vm.prank(eventManager);
        ticketNFT.mint(buyer1, 1);
        assertEq(ticketNFT.totalSupply(), 1, "Supply should be 1 after first mint");
        
        // Second mint
        vm.prank(eventManager);
        ticketNFT.mint(buyer2, 2);
        assertEq(ticketNFT.totalSupply(), 2, "Supply should be 2 after second mint");
        
        // Third mint
        vm.prank(eventManager);
        ticketNFT.mint(buyer3, 3);
        assertEq(ticketNFT.totalSupply(), 3, "Supply should be 3 after third mint");
    }

    function test_Mint_EmitsTicketMintedEventWithCorrectParameters() public {
        address buyer = makeAddr("buyer");
        uint256 tokenId = 42;
        
        // Setup expectation: check all indexed parameters
        vm.expectEmit(true, true, false, true);
        emit TicketMinted(buyer, tokenId);
        
        // Execute mint
        vm.prank(eventManager);
        ticketNFT.mint(buyer, tokenId);
        
        // If we reach here, the event was emitted correctly
        // Additional verification
        assertEq(ticketNFT.ownerOf(tokenId), buyer, "Buyer should own the token");
    }

    // Event declaration for testing
    event TicketMinted(address indexed to, uint256 indexed tokenId);
}