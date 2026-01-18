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

    
}