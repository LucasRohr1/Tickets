// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {EventManager} from "../../src/EventManager.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// Mock V2 for upgrade testing
contract EventManagerV2 is EventManager {
    // Add a new function to verify upgrade worked
    function version() external pure returns (uint256) {
        return 2;
    }
}

contract EventManagerTest is Test {
    EventManager public eventManager;
    EventManager public implementation;
    
    // Mock addresses
    address public mockUSDC;
    address public mockMarketplace;
    string public baseTokenURI = "ipfs://QmTest/";
    
    // Test actors
    address public owner = makeAddr("owner");
    address public host = makeAddr("host");
    address public buyer = makeAddr("buyer");

    // Events (copied from EventManager for testing)
    event EventCreated(
        uint256 indexed eventId,
        address indexed host,
        string name,
        uint256 eventDate,
        uint256 capacity,
        uint256 ticketPrice,
        address ticketNFT
    );
    
    event TicketsPurchased(
        uint256 indexed eventId,
        address indexed buyer,
        uint256[] seatNumbers,
        uint256 totalPrice
    );

    event HostWithdrawal(
        address indexed host,
        uint256 amount
    );

    event MarketplaceUpdated(
        address indexed oldMarketplace,
        address indexed newMarketplace
    );

    function setUp() public {
        // Deploy mock contracts
        mockUSDC = makeAddr("mockUSDC");
        mockMarketplace = makeAddr("mockMarketplace");
        
        // Deploy implementation
        implementation = new EventManager();
        
        // Encode initialize call
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            baseTokenURI
        );
        
        // Deploy proxy and initialize (from owner)
        vm.prank(owner);
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        eventManager = EventManager(address(proxy));
    }

    // ============================================
    // CONSTRUCTOR TESTS
    // ============================================
    
    function test_Constructor_DisablesInitializers() public {
        // The implementation contract should not be initializable
        vm.expectRevert();
        implementation.initialize(mockUSDC, mockMarketplace, baseTokenURI);
    }

    // ============================================
    // INITIALIZE TESTS - Success Case
    // ============================================
    
    function test_Initialize_Success() public view {
        // Verify all state variables are set correctly
        assertEq(address(eventManager.USDC()), mockUSDC, "USDC address incorrect");
        assertEq(eventManager.marketplace(), mockMarketplace, "Marketplace address incorrect");
        assertEq(eventManager.baseTokenURI(), baseTokenURI, "Base URI incorrect");
        assertEq(eventManager.nextEventId(), 1, "nextEventId should start at 1");
        assertEq(eventManager.owner(), owner, "Owner should be the initializer");
    }

    // ============================================
    // INITIALIZE TESTS - Invalid Parameters
    // ============================================
    
    function test_Initialize_RevertsIf_USDCIsZeroAddress() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            address(0),  // Invalid USDC address
            mockMarketplace,
            baseTokenURI
        );
        
        vm.expectRevert("Invalid USDC address");
        new ERC1967Proxy(address(newImplementation), initData);
    }
    
    function test_Initialize_RevertsIf_MarketplaceIsZeroAddress() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            address(0),  // Invalid marketplace address
            baseTokenURI
        );
        
        vm.expectRevert("Invalid Marketplace address");
        new ERC1967Proxy(address(newImplementation), initData);
    }
    
    function test_Initialize_RevertsIf_BaseURIIsEmpty() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            ""  // Empty base URI
        );
        
        vm.expectRevert("Base URI cannot be empty");
        new ERC1967Proxy(address(newImplementation), initData);
    }

    // ============================================
    // INITIALIZE TESTS - Reentrancy Protection
    // ============================================
    
    function test_Initialize_CannotBeCalledTwice() public {
        // Try to initialize the already initialized proxy
        vm.expectRevert();
        eventManager.initialize(mockUSDC, mockMarketplace, baseTokenURI);
    }

    // ============================================
    // UPGRADE TESTS - Authorization
    // ============================================
    
    function test_AuthorizeUpgrade_OnlyOwnerCanUpgrade() public {
        // Deploy new implementation
        EventManager newImplementation = new EventManager();
        
        // Owner can upgrade
        vm.prank(owner);
        eventManager.upgradeToAndCall(address(newImplementation), "");
        
        // Verify upgrade succeeded by checking implementation address
        // Note: This tests that no revert occurred
    }
    
    function test_AuthorizeUpgrade_RevertsIf_NonOwnerTriesToUpgrade() public {
        // Deploy new implementation
        EventManager newImplementation = new EventManager();
        
        address nonOwner = makeAddr("nonOwner");
        
        // Non-owner cannot upgrade
        vm.prank(nonOwner);
        vm.expectRevert();
        eventManager.upgradeToAndCall(address(newImplementation), "");
    }
    
    // ============================================
    // UPGRADE TESTS - Storage Preservation
    // ============================================
    
    function test_Upgrade_PreservesStorageState() public {
        // Deploy V2 implementation
        EventManagerV2 newImplementation = new EventManagerV2();
        
        // Store state before upgrade
        address usdcBefore = address(eventManager.USDC());
        address marketplaceBefore = eventManager.marketplace();
        string memory baseURIBefore = eventManager.baseTokenURI();
        uint256 nextEventIdBefore = eventManager.nextEventId();
        address ownerBefore = eventManager.owner();
        
        // Perform upgrade
        vm.prank(owner);
        eventManager.upgradeToAndCall(address(newImplementation), "");
        
        // Cast to V2 to access new functions
        EventManagerV2 eventManagerV2 = EventManagerV2(address(eventManager));
        
        // Verify storage is preserved
        assertEq(address(eventManagerV2.USDC()), usdcBefore, "USDC changed");
        assertEq(eventManagerV2.marketplace(), marketplaceBefore, "Marketplace changed");
        assertEq(eventManagerV2.baseTokenURI(), baseURIBefore, "Base URI changed");
        assertEq(eventManagerV2.nextEventId(), nextEventIdBefore, "NextEventId changed");
        assertEq(eventManagerV2.owner(), ownerBefore, "Owner changed");
        
        // Verify new functionality works
        assertEq(eventManagerV2.version(), 2, "Version should be 2");
    }

    // ============================================
    // CREATE EVENT TESTS - Success Case
    // ============================================
    
    function test_CreateEvent_Success() public {
        // Setup
        string memory eventName = "Rock Concert 2026";
        uint256 eventDate = block.timestamp + 30 days;
        uint256 capacity = 1000;
        uint256 ticketPrice = 100e6; // 100 USDC (6 decimals)
        uint256 maxTicketsPerUser = 5;
        
        // Store nextEventId before
        uint256 expectedEventId = eventManager.nextEventId();
        
        // Create event
        vm.prank(host);
        uint256 eventId = eventManager.createEvent(
            eventName,
            eventDate,
            capacity,
            ticketPrice,
            maxTicketsPerUser
        );
        
        // Verify event ID
        assertEq(eventId, expectedEventId, "Event ID mismatch");
        assertEq(eventManager.nextEventId(), expectedEventId + 1, "nextEventId not incremented");
        
        // Get event using helper function (avoids stack too deep)
        EventManager.Event memory eventData = eventManager.getEvent(eventId);
        
        // Verify event data
        assertEq(eventData.eventId, eventId, "Stored event ID incorrect");
        assertEq(eventData.host, host, "Host incorrect");
        assertEq(eventData.name, eventName, "Name incorrect");
        assertEq(eventData.eventDate, eventDate, "Date incorrect");
        assertEq(eventData.capacity, capacity, "Capacity incorrect");
        assertEq(eventData.ticketPrice, ticketPrice, "Price incorrect");
        assertEq(eventData.maxTicketsPerUser, maxTicketsPerUser, "Max tickets incorrect");
        assertTrue(eventData.ticketNFT != address(0), "TicketNFT not deployed");
        assertTrue(eventData.isActive, "Event should be active");
        assertEq(eventData.ticketsSold, 0, "Tickets sold should be 0");
    }

    // ============================================
    // CREATE EVENT TESTS - Invalid Parameters
    // ============================================
    
    function test_CreateEvent_RevertsIf_NameIsEmpty() public {
        vm.prank(host);
        vm.expectRevert("Event name cannot be empty");
        eventManager.createEvent(
            "",  // Empty name
            block.timestamp + 30 days,
            1000,
            100e6,
            5
        );
    }
    
    function test_CreateEvent_RevertsIf_DateIsInPast() public {
        // Warp to specific time to ensure timestamp is in past
        vm.warp(100 days);
        
        vm.prank(host);
        vm.expectRevert("Event date must be in the future");
        eventManager.createEvent(
            "Concert",
            50 days,  // Past date (current time is 100 days)
            1000,
            100e6,
            5
        );
    }
    
    function test_CreateEvent_RevertsIf_CapacityIsZero() public {
        vm.prank(host);
        vm.expectRevert("Capacity must be greater than 0");
        eventManager.createEvent(
            "Concert",
            block.timestamp + 30 days,
            0,  // Zero capacity
            100e6,
            5
        );
    }
    
    function test_CreateEvent_RevertsIf_PriceIsZero() public {
        vm.prank(host);
        vm.expectRevert("Ticket price must be greater than 0");
        eventManager.createEvent(
            "Concert",
            block.timestamp + 30 days,
            1000,
            0,  // Zero price
            5
        );
    }
    
    function test_CreateEvent_RevertsIf_MaxTicketsIsZero() public {
        vm.prank(host);
        vm.expectRevert("Invalid max tickets per user");
        eventManager.createEvent(
            "Concert",
            block.timestamp + 30 days,
            1000,
            100e6,
            0  // Zero max tickets
        );
    }
    
    function test_CreateEvent_RevertsIf_MaxTicketsExceedsCapacity() public {
        vm.prank(host);
        vm.expectRevert("Invalid max tickets per user");
        eventManager.createEvent(
            "Concert",
            block.timestamp + 30 days,
            100,   // Capacity 100
            100e6,
            101    // Max tickets 101 (exceeds capacity)
        );
    }
    
    // ============================================
    // CREATE EVENT TESTS - Event Emission
    // ============================================
    
    function test_CreateEvent_EmitsEventCreated() public {
        string memory eventName = "Rock Concert";
        uint256 eventDate = block.timestamp + 30 days;
        uint256 capacity = 1000;
        uint256 ticketPrice = 100e6;
        uint256 maxTicketsPerUser = 5;
        uint256 expectedEventId = eventManager.nextEventId();
        
        // Expect EventCreated to be emitted
        // Check first 3 indexed params (eventId, host, ticketNFT)
        // Skip checking ticketNFT address as it's computed deterministically
        vm.expectEmit(true, true, false, false);
        emit EventCreated(
            expectedEventId,
            host,
            eventName,
            eventDate,
            capacity,
            ticketPrice,
            address(0)  // Don't check ticketNFT address
        );
        
        vm.prank(host);
        uint256 eventId = eventManager.createEvent(
            eventName,
            eventDate,
            capacity,
            ticketPrice,
            maxTicketsPerUser
        );
        
        // Verify event was created and has ticketNFT
        EventManager.Event memory eventData = eventManager.getEvent(eventId);
        assertTrue(eventData.ticketNFT != address(0), "TicketNFT should be deployed");
    }

       // ============================================
    // HELPER FUNCTIONS
    // ============================================
    
    function createTestEvent() internal returns (uint256 eventId) {
        vm.prank(host);
        eventId = eventManager.createEvent(
            "Test Concert",
            block.timestamp + 30 days,
            100,     // capacity
            50e6,    // 50 USDC per ticket
            10       // max 10 tickets per user
        );
    }

    // ============================================
    // BUY TICKETS TESTS - Success Case
    // ============================================
    
    function test_BuyTickets_Success() public {
        // Create event
        uint256 eventId = createTestEvent();
        
        // Setup: Mock USDC approval and transfer
        uint256[] memory seats = new uint256[](2);
        seats[0] = 1;
        seats[1] = 2;
        uint256 totalPrice = 100e6; // 2 tickets * 50 USDC
        
        // Mock USDC to allow transfer
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector, buyer, address(eventManager), totalPrice),
            abi.encode(true)
        );
        
        // Buy tickets
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify tickets were sold
        EventManager.Event memory eventData = eventManager.getEvent(eventId);
        assertEq(eventData.ticketsSold, 2, "Tickets sold should be 2");
        
        // Verify user ticket count
        assertEq(eventManager.getUserTicketCount(eventId, buyer), 2, "User should have 2 tickets");
        
        // Verify host balance
        assertEq(eventManager.getHostBalance(host), totalPrice, "Host balance incorrect");
        
        // Verify seats are occupied
        assertFalse(eventManager.isSeatAvailable(eventId, 1), "Seat 1 should be occupied");
        assertFalse(eventManager.isSeatAvailable(eventId, 2), "Seat 2 should be occupied");
    }

    // ============================================
    // BUY TICKETS TESTS - Validations
    // ============================================
    
    function test_BuyTickets_RevertsIf_QuantityIsZero() public {
        uint256 eventId = createTestEvent();
        
        uint256[] memory emptySeats = new uint256[](0);
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.InvalidTicketQuantity.selector);
        eventManager.buyTickets(eventId, emptySeats);
    }
    
    function test_BuyTickets_RevertsIf_EventDoesNotExist() public {
        uint256[] memory seats = new uint256[](1);
        seats[0] = 1;
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.EventDoesNotExist.selector);
        eventManager.buyTickets(999, seats); // Non-existent event
    }
    
    function test_BuyTickets_RevertsIf_SeatNumberIsZero() public {
        uint256 eventId = createTestEvent();
        
        uint256[] memory seats = new uint256[](1);
        seats[0] = 0; // Invalid seat number
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.InvalidSeatNumber.selector);
        eventManager.buyTickets(eventId, seats);
    }
    
    function test_BuyTickets_RevertsIf_SeatNumberExceedsCapacity() public {
        uint256 eventId = createTestEvent();
        
        uint256[] memory seats = new uint256[](1);
        seats[0] = 101; // Capacity is 100
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.InvalidSeatNumber.selector);
        eventManager.buyTickets(eventId, seats);
    }
    
    function test_BuyTickets_RevertsIf_SeatAlreadySold() public {
        uint256 eventId = createTestEvent();
        
        uint256[] memory seats = new uint256[](1);
        seats[0] = 5;
        
        // Mock USDC for first purchase
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // First buyer purchases seat 5
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Second buyer tries to purchase same seat
        address buyer2 = makeAddr("buyer2");
        vm.prank(buyer2);
        vm.expectRevert(EventManager.SeatAlreadySold.selector);
        eventManager.buyTickets(eventId, seats);
    }
    
    function test_BuyTickets_RevertsIf_ExceedsMaxTicketsPerUser() public {
        uint256 eventId = createTestEvent();
        // Max tickets per user is 10
        
        // Try to buy 11 tickets
        uint256[] memory seats = new uint256[](11);
        for (uint256 i = 0; i < 11; i++) {
            seats[i] = i + 1;
        }
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.ExceedsMaxTicketsPerUser.selector);
        eventManager.buyTickets(eventId, seats);
    }
    
    function test_BuyTickets_RevertsIf_ExceedsMaxTicketsAcrossMultiplePurchases() public {
        uint256 eventId = createTestEvent();
        // Max tickets per user is 10
        
        // Mock USDC
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // First purchase: 6 tickets
        uint256[] memory seats1 = new uint256[](6);
        for (uint256 i = 0; i < 6; i++) {
            seats1[i] = i + 1;
        }
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats1);
        
        // Second purchase: try to buy 5 more (would total 11)
        uint256[] memory seats2 = new uint256[](5);
        for (uint256 i = 0; i < 5; i++) {
            seats2[i] = i + 10;
        }
        vm.prank(buyer);
        vm.expectRevert(EventManager.ExceedsMaxTicketsPerUser.selector);
        eventManager.buyTickets(eventId, seats2);
    }

    // ============================================
    // WITHDRAW HOST BALANCE TESTS - Success Case
    // ============================================
    
    function test_WithdrawHostBalance_Success() public {
        // Setup: Create event and simulate ticket sales
        uint256 eventId = createTestEvent();
        uint256 ticketPrice = 50e6; // 50 USDC
        uint256[] memory seats = new uint256[](2);
        seats[0] = 1;
        seats[1] = 2;
        uint256 expectedBalance = ticketPrice * 2; // 100 USDC
        
        // Mock USDC transferFrom for ticket purchase
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector, buyer, address(eventManager), expectedBalance),
            abi.encode(true)
        );
        
        // Buyer purchases tickets (this credits host balance)
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify host balance before withdrawal
        assertEq(eventManager.getHostBalance(host), expectedBalance, "Host balance incorrect before withdrawal");
        
        // Mock USDC transfer for withdrawal
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transfer.selector, host, expectedBalance),
            abi.encode(true)
        );
        
        // Host withdraws balance
        vm.prank(host);
        eventManager.withdrawHostBalance();
        
        // Verify balance is now zero
        assertEq(eventManager.getHostBalance(host), 0, "Host balance should be 0 after withdrawal");
    }

    // ============================================
    // WITHDRAW HOST BALANCE TESTS - Revert Cases
    // ============================================
    
    function test_WithdrawHostBalance_RevertsIf_BalanceIsZero() public {
        // Host with no balance tries to withdraw
        vm.prank(host);
        vm.expectRevert(EventManager.NoBalanceToWithdraw.selector);
        eventManager.withdrawHostBalance();
    }

    // ============================================
    // WITHDRAW HOST BALANCE TESTS - Event Emission
    // ============================================
    
    function test_WithdrawHostBalance_EmitsHostWithdrawal() public {
        // Setup: Create event and simulate ticket sale
        uint256 eventId = createTestEvent();
        uint256 ticketPrice = 50e6;
        uint256[] memory seats = new uint256[](1);
        seats[0] = 1;
        
        // Mock USDC for ticket purchase
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buyer purchases ticket
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        uint256 expectedAmount = ticketPrice;
        
        // Mock USDC for withdrawal
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transfer.selector, host, expectedAmount),
            abi.encode(true)
        );
        
        // Expect HostWithdrawal event
        vm.expectEmit(true, false, false, true);
        emit HostWithdrawal(host, expectedAmount);
        
        // Host withdraws
        vm.prank(host);
        eventManager.withdrawHostBalance();
    }

    // ============================================
    // UPDATE MARKETPLACE TESTS - Success Case
    // ============================================
    
    function test_UpdateMarketplace_Success() public {
        // Setup: Create a new marketplace address
        address newMarketplace = makeAddr("newMarketplace");
        
        // Get old marketplace address
        address oldMarketplace = eventManager.marketplace();
        assertEq(oldMarketplace, mockMarketplace, "Initial marketplace incorrect");
        
        // Owner updates marketplace
        vm.prank(owner);
        eventManager.updateMarketplace(newMarketplace);
        
        // Verify marketplace was updated
        assertEq(eventManager.marketplace(), newMarketplace, "Marketplace not updated");
    }

    // ============================================
    // UPDATE MARKETPLACE TESTS - Access Control
    // ============================================
    
    function test_UpdateMarketplace_RevertsIf_CallerIsNotOwner() public {
        // Setup: Non-owner tries to update marketplace
        address newMarketplace = makeAddr("newMarketplace");
        address nonOwner = makeAddr("nonOwner");
        
        // Non-owner tries to update (should revert with OwnableUnauthorizedAccount)
        vm.prank(nonOwner);
        vm.expectRevert();
        eventManager.updateMarketplace(newMarketplace);
    }

    // ============================================
    // UPDATE MARKETPLACE TESTS - Validation
    // ============================================
    
    function test_UpdateMarketplace_RevertsIf_AddressIsZero() public {
        // Owner tries to set marketplace to address(0)
        vm.prank(owner);
        vm.expectRevert(EventManager.InvalidAddress.selector);
        eventManager.updateMarketplace(address(0));
    }

    // ============================================
    // UPDATE MARKETPLACE TESTS - Event Emission
    // ============================================
    
    function test_UpdateMarketplace_EmitsMarketplaceUpdated() public {
        // Setup: Create new marketplace address
        address newMarketplace = makeAddr("newMarketplace");
        address oldMarketplace = eventManager.marketplace();
        
        // Expect MarketplaceUpdated event
        vm.expectEmit(true, true, false, false);
        emit MarketplaceUpdated(oldMarketplace, newMarketplace);
        
        // Owner updates marketplace
        vm.prank(owner);
        eventManager.updateMarketplace(newMarketplace);
    }

    // ============================================
    // UPDATE MARKETPLACE TESTS - Edge Cases
    // ============================================
    
    function test_UpdateMarketplace_CanUpdateMultipleTimes() public {
        // First update
        address marketplace1 = makeAddr("marketplace1");
        vm.prank(owner);
        eventManager.updateMarketplace(marketplace1);
        assertEq(eventManager.marketplace(), marketplace1, "First update failed");
        
        // Second update
        address marketplace2 = makeAddr("marketplace2");
        vm.prank(owner);
        eventManager.updateMarketplace(marketplace2);
        assertEq(eventManager.marketplace(), marketplace2, "Second update failed");
        
        // Third update
        address marketplace3 = makeAddr("marketplace3");
        vm.prank(owner);
        eventManager.updateMarketplace(marketplace3);
        assertEq(eventManager.marketplace(), marketplace3, "Third update failed");
    }

    function test_UpdateMarketplace_EventEmitsOldAndNewAddresses() public {
        // Setup: Update marketplace once
        address marketplace1 = makeAddr("marketplace1");
        vm.prank(owner);
        eventManager.updateMarketplace(marketplace1);
        
        // Now update again and verify event contains correct old address
        address marketplace2 = makeAddr("marketplace2");
        
        // Expect event with marketplace1 as old address
        vm.expectEmit(true, true, false, false);
        emit MarketplaceUpdated(marketplace1, marketplace2);
        
        vm.prank(owner);
        eventManager.updateMarketplace(marketplace2);
    }

}