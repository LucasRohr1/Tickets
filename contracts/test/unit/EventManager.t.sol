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

// Test harness that exposes internal state modification for testing
contract EventManagerHarness is EventManager {
    // Allows tests to deactivate an event
    function setEventActive(uint256 _eventId, bool _isActive) external {
        events[_eventId].isActive = _isActive;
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
    address public protocolRecipient = makeAddr("protocolRecipient");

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

    event BaseTokenURIUpdated(
        string newBaseURI
    );

    event ProtocolFeesCollected(
        uint256 indexed eventId,
        uint256 feeAmount
    );

    event ProtocolFeesWithdrawn(
        address indexed recipient,
        uint256 amount
    );

    event ProtocolFeeRecipientUpdated(
        address indexed oldRecipient,
        address indexed newRecipient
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
            baseTokenURI,
            protocolRecipient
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
        implementation.initialize(mockUSDC, mockMarketplace, baseTokenURI, protocolRecipient);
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
        assertEq(eventManager.protocolFeeRecipient(), protocolRecipient, "Protocol recipient incorrect");
        assertEq(eventManager.getProtocolBalance(), 0, "Protocol balance should start at 0");
        assertEq(eventManager.PROTOCOL_FEE_BPS(), 100, "Protocol fee should be 100 bps (1%)");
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
            baseTokenURI,
            protocolRecipient
        );
        
        vm.expectRevert("Invalid USDC address");
        new ERC1967Proxy(address(newImplementation), initData);
    }
    
    // NOTE: This test is commented out because the deployment script requires
    // passing address(0) initially for marketplace, which is then set via updateMarketplace()
    // function test_Initialize_RevertsIf_MarketplaceIsZeroAddress() public {
    //     EventManager newImplementation = new EventManager();
    //     
    //     bytes memory initData = abi.encodeWithSelector(
    //         EventManager.initialize.selector,
    //         mockUSDC,
    //         address(0),  // Invalid marketplace address
    //         baseTokenURI,
    //         protocolRecipient
    //     );
    //     
    //     vm.expectRevert("Invalid Marketplace address");
    //     new ERC1967Proxy(address(newImplementation), initData);
    // }
    
    function test_Initialize_RevertsIf_BaseURIIsEmpty() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            "",  // Empty base URI
            protocolRecipient
        );
        
        vm.expectRevert("Base URI cannot be empty");
        new ERC1967Proxy(address(newImplementation), initData);
    }
    
    function test_Initialize_RevertsIf_ProtocolRecipientIsZeroAddress() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            baseTokenURI,
            address(0)  // Invalid protocol recipient
        );
        
        vm.expectRevert("Invalid protocol fee recipient");
        new ERC1967Proxy(address(newImplementation), initData);
    }

    // ============================================
    // INITIALIZE TESTS - Reentrancy Protection
    // ============================================
    
    function test_Initialize_CannotBeCalledTwice() public {
        // Try to initialize the already initialized proxy
        vm.expectRevert();
        eventManager.initialize(mockUSDC, mockMarketplace, baseTokenURI, protocolRecipient);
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
        string memory eventBaseURI = "ipfs://QmRockConcert2026/";
        
        // Store nextEventId before
        uint256 expectedEventId = eventManager.nextEventId();
        
        // Create event
        vm.prank(host);
        uint256 eventId = eventManager.createEvent(
            eventName,
            eventDate,
            capacity,
            ticketPrice,
            maxTicketsPerUser,
            eventBaseURI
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
            5,
            "ipfs://QmTest/"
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
            5,
            "ipfs://QmTest/"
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
            5,
            "ipfs://QmTest/"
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
            5,
            "ipfs://QmTest/"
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
            0,  // Zero max tickets
            "ipfs://QmTest/"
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
            101,   // Max tickets 101 (exceeds capacity)
            "ipfs://QmTest/"
        );
    }
    
    function test_CreateEvent_RevertsIf_BaseURIIsEmpty() public {
        vm.prank(host);
        vm.expectRevert("Base URI cannot be empty");
        eventManager.createEvent(
            "Concert",
            block.timestamp + 30 days,
            1000,
            100e6,
            5,
            ""  // Empty base URI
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
            maxTicketsPerUser,
            "ipfs://QmRockConcert/"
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
            10,      // max 10 tickets per user
            "ipfs://QmTestEvent/" // base URI for test event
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
        
        // Verify host receives 99% and protocol receives 1%
        uint256 protocolFee = (totalPrice * 100) / 10000; // 1% = 1e6
        uint256 hostPayment = totalPrice - protocolFee;    // 99% = 99e6
        
        assertEq(eventManager.getHostBalance(host), hostPayment, "Host should receive 99%");
        assertEq(eventManager.getProtocolBalance(), protocolFee, "Protocol should receive 1%");
        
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

    function test_BuyTickets_RevertsIf_EventNotActive() public {
        // Deploy harness version for this specific test
        EventManagerHarness harnessImpl = new EventManagerHarness();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            baseTokenURI,
            protocolRecipient
        );
        
        vm.prank(owner);
        ERC1967Proxy harnessProxy = new ERC1967Proxy(address(harnessImpl), initData);
        EventManagerHarness harness = EventManagerHarness(address(harnessProxy));
        
        // Create event using harness
        vm.prank(host);
        uint256 eventId = harness.createEvent(
            "Test Concert",
            block.timestamp + 30 days,
            100,
            50e6,
            10,
            "ipfs://QmTestHarness/"
        );
        
        // Verify event is active
        EventManager.Event memory eventData = harness.getEvent(eventId);
        assertTrue(eventData.isActive, "Event should be active initially");
        
        // Deactivate the event using harness function
        harness.setEventActive(eventId, false);
        
        // Verify event is now inactive
        eventData = harness.getEvent(eventId);
        assertFalse(eventData.isActive, "Event should be inactive after deactivation");
        
        // Try to buy tickets for inactive event
        uint256[] memory seats = new uint256[](1);
        seats[0] = 1;
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.EventNotActive.selector);
        harness.buyTickets(eventId, seats);
    }

    function test_BuyTickets_RevertsIf_DuplicateSeatNumbers() public {
        uint256 eventId = createTestEvent();
        
        // Try to buy the same seat twice in one transaction
        uint256[] memory seats = new uint256[](3);
        seats[0] = 5;
        seats[1] = 10;
        seats[2] = 5;  // Duplicate of seat 5
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.SeatAlreadySold.selector);
        eventManager.buyTickets(eventId, seats);
    }

    function test_BuyTickets_RevertsIf_AllSeatsDuplicate() public {
        uint256 eventId = createTestEvent();
        
        // All seats are duplicates
        uint256[] memory seats = new uint256[](3);
        seats[0] = 1;
        seats[1] = 1;  // Duplicate
        seats[2] = 1;  // Duplicate
        
        vm.prank(buyer);
        vm.expectRevert(EventManager.SeatAlreadySold.selector);
        eventManager.buyTickets(eventId, seats);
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
        uint256 totalPrice = ticketPrice * 2; // 100 USDC
        uint256 protocolFee = (totalPrice * 100) / 10000; // 1 USDC
        uint256 expectedBalance = totalPrice - protocolFee; // 99 USDC
        
        // Mock USDC transferFrom for ticket purchase
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector, buyer, address(eventManager), totalPrice),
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
        
        uint256 protocolFee = (ticketPrice * 100) / 10000;
        uint256 expectedAmount = ticketPrice - protocolFee;
        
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

    // ============================================
    // SET BASE TOKEN URI TESTS - Success Case
    // ============================================
    
    function test_SetBaseTokenURI_Success() public {
        // Setup: Create new IPFS URI
        string memory newBaseURI = "ipfs://QmNewHash123/";
        
        // Get old base URI
        string memory oldBaseURI = eventManager.baseTokenURI();
        assertEq(oldBaseURI, baseTokenURI, "Initial base URI incorrect");
        
        // Owner updates base URI
        vm.prank(owner);
        eventManager.setBaseTokenURI(newBaseURI);
        
        // Verify base URI was updated
        assertEq(eventManager.baseTokenURI(), newBaseURI, "Base URI not updated");
    }

    // ============================================
    // SET BASE TOKEN URI TESTS - Access Control
    // ============================================
    
    function test_SetBaseTokenURI_RevertsIf_CallerIsNotOwner() public {
        // Setup: Non-owner tries to update base URI
        string memory newBaseURI = "ipfs://QmNewHash/";
        address nonOwner = makeAddr("nonOwner");
        
        // Non-owner tries to update (should revert)
        vm.prank(nonOwner);
        vm.expectRevert();
        eventManager.setBaseTokenURI(newBaseURI);
    }

    // ============================================
    // SET BASE TOKEN URI TESTS - Validation
    // ============================================
    
    function test_SetBaseTokenURI_RevertsIf_URIIsEmpty() public {
        // Owner tries to set empty URI
        vm.prank(owner);
        vm.expectRevert(EventManager.InvalidAddress.selector);
        eventManager.setBaseTokenURI("");
    }

    // ============================================
    // SET BASE TOKEN URI TESTS - Event Emission
    // ============================================
    
    function test_SetBaseTokenURI_EmitsBaseTokenURIUpdated() public {
        // Setup: Create new URI
        string memory newBaseURI = "ipfs://QmNewIPFSHash/";
        
        // Expect BaseTokenURIUpdated event
        vm.expectEmit(false, false, false, true);
        emit BaseTokenURIUpdated(newBaseURI);
        
        // Owner updates base URI
        vm.prank(owner);
        eventManager.setBaseTokenURI(newBaseURI);
    }

    // ============================================
    // SET BASE TOKEN URI TESTS - Edge Cases
    // ============================================
    
    function test_SetBaseTokenURI_CanUpdateMultipleTimes() public {
        // Scenario: Migrating IPFS hosting multiple times
        
        // First update
        string memory uri1 = "ipfs://QmFirstHost/";
        vm.prank(owner);
        eventManager.setBaseTokenURI(uri1);
        assertEq(eventManager.baseTokenURI(), uri1, "First update failed");
        
        // Second update (migrate to new IPFS provider)
        string memory uri2 = "ipfs://QmSecondHost/";
        vm.prank(owner);
        eventManager.setBaseTokenURI(uri2);
        assertEq(eventManager.baseTokenURI(), uri2, "Second update failed");
        
        // Third update (migrate again)
        string memory uri3 = "ipfs://QmThirdHost/";
        vm.prank(owner);
        eventManager.setBaseTokenURI(uri3);
        assertEq(eventManager.baseTokenURI(), uri3, "Third update failed");
    }

    function test_SetBaseTokenURI_WorksWithDifferentIPFSFormats() public {
        // Test with standard IPFS format
        string memory ipfsURI = "ipfs://QmHash123/";
        vm.prank(owner);
        eventManager.setBaseTokenURI(ipfsURI);
        assertEq(eventManager.baseTokenURI(), ipfsURI, "IPFS URI failed");
        
        // Test with HTTP gateway format
        string memory httpURI = "https://ipfs.io/ipfs/QmHash456/";
        vm.prank(owner);
        eventManager.setBaseTokenURI(httpURI);
        assertEq(eventManager.baseTokenURI(), httpURI, "HTTP URI failed");
        
        // Test with custom gateway
        string memory customURI = "https://gateway.pinata.cloud/ipfs/QmHash789/";
        vm.prank(owner);
        eventManager.setBaseTokenURI(customURI);
        assertEq(eventManager.baseTokenURI(), customURI, "Custom gateway URI failed");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - getEvent()
    // ============================================
    
    function test_GetEvent_ReturnsCorrectEventData() public {
        // Create an event with specific parameters
        string memory eventName = "Tech Conference 2026";
        uint256 eventDate = block.timestamp + 60 days;
        uint256 capacity = 500;
        uint256 ticketPrice = 75e6;
        uint256 maxTicketsPerUser = 8;
        
        vm.prank(host);
        uint256 eventId = eventManager.createEvent(
            eventName,
            eventDate,
            capacity,
            ticketPrice,
            maxTicketsPerUser,
            "ipfs://QmTechConf2026/"
        );
        
        // Get event data using view function
        EventManager.Event memory eventData = eventManager.getEvent(eventId);
        
        // Verify all fields are correct
        assertEq(eventData.eventId, eventId, "Event ID mismatch");
        assertEq(eventData.host, host, "Host mismatch");
        assertEq(eventData.name, eventName, "Name mismatch");
        assertEq(eventData.eventDate, eventDate, "Date mismatch");
        assertEq(eventData.capacity, capacity, "Capacity mismatch");
        assertEq(eventData.ticketPrice, ticketPrice, "Price mismatch");
        assertEq(eventData.maxTicketsPerUser, maxTicketsPerUser, "Max tickets mismatch");
        assertTrue(eventData.ticketNFT != address(0), "TicketNFT not deployed");
        assertTrue(eventData.isActive, "Event should be active");
        assertEq(eventData.ticketsSold, 0, "Tickets sold should be 0");
    }

    function test_GetEvent_ReturnsDefaultValuesForNonExistentEvent() public {
        // Query non-existent event
        uint256 nonExistentEventId = 999;
        EventManager.Event memory eventData = eventManager.getEvent(nonExistentEventId);
        
        // Verify all fields are default/zero values
        assertEq(eventData.eventId, 0, "EventId should be 0");
        assertEq(eventData.host, address(0), "Host should be zero address");
        assertEq(eventData.name, "", "Name should be empty");
        assertEq(eventData.eventDate, 0, "Date should be 0");
        assertEq(eventData.capacity, 0, "Capacity should be 0");
        assertEq(eventData.ticketPrice, 0, "Price should be 0");
        assertEq(eventData.maxTicketsPerUser, 0, "Max tickets should be 0");
        assertEq(eventData.ticketNFT, address(0), "TicketNFT should be zero address");
        assertFalse(eventData.isActive, "Event should not be active");
        assertEq(eventData.ticketsSold, 0, "Tickets sold should be 0");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - isSeatAvailable()
    // ============================================
    
    function test_IsSeatAvailable_ReturnsTrueForAvailableSeat() public {
        uint256 eventId = createTestEvent();
        
        // Check that seats 1-100 are available (capacity is 100)
        assertTrue(eventManager.isSeatAvailable(eventId, 1), "Seat 1 should be available");
        assertTrue(eventManager.isSeatAvailable(eventId, 50), "Seat 50 should be available");
        assertTrue(eventManager.isSeatAvailable(eventId, 100), "Seat 100 should be available");
    }

    function test_IsSeatAvailable_ReturnsFalseForOccupiedSeat() public {
        uint256 eventId = createTestEvent();
        
        // Mock USDC transfer
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buy seat 42
        uint256[] memory seats = new uint256[](1);
        seats[0] = 42;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify seat 42 is now occupied
        assertFalse(eventManager.isSeatAvailable(eventId, 42), "Seat 42 should be occupied");
        
        // Verify other seats are still available
        assertTrue(eventManager.isSeatAvailable(eventId, 41), "Seat 41 should be available");
        assertTrue(eventManager.isSeatAvailable(eventId, 43), "Seat 43 should be available");
    }

    function test_IsSeatAvailable_ReturnsTrueForNonExistentEvent() public {
        // Non-existent events have all seats "available" (default false = available)
        assertTrue(eventManager.isSeatAvailable(999, 1), "Non-existent event seat should return true");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - getUserTicketCount()
    // ============================================
    
    function test_GetUserTicketCount_ReturnsZeroForUserWithNoTickets() public {
        uint256 eventId = createTestEvent();
        
        // Check ticket count for user who hasn't purchased
        assertEq(eventManager.getUserTicketCount(eventId, buyer), 0, "Should have 0 tickets");
    }

    function test_GetUserTicketCount_ReturnsCorrectCountAfterPurchase() public {
        uint256 eventId = createTestEvent();
        
        // Mock USDC
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buy 3 tickets
        uint256[] memory seats = new uint256[](3);
        seats[0] = 1;
        seats[1] = 2;
        seats[2] = 3;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify count
        assertEq(eventManager.getUserTicketCount(eventId, buyer), 3, "Should have 3 tickets");
    }

    function test_GetUserTicketCount_AccumulatesAcrossMultiplePurchases() public {
        uint256 eventId = createTestEvent();
        
        // Mock USDC
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // First purchase: 2 tickets
        uint256[] memory seats1 = new uint256[](2);
        seats1[0] = 1;
        seats1[1] = 2;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats1);
        assertEq(eventManager.getUserTicketCount(eventId, buyer), 2, "Should have 2 tickets");
        
        // Second purchase: 3 more tickets
        uint256[] memory seats2 = new uint256[](3);
        seats2[0] = 10;
        seats2[1] = 11;
        seats2[2] = 12;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats2);
        assertEq(eventManager.getUserTicketCount(eventId, buyer), 5, "Should have 5 tickets total");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - getHostBalance()
    // ============================================
    
    function test_GetHostBalance_ReturnsZeroForHostWithNoSales() public {
        // Host with no events or sales
        assertEq(eventManager.getHostBalance(host), 0, "Host balance should be 0");
    }

    function test_GetHostBalance_ReturnsCorrectBalanceAfterSales() public {
        uint256 eventId = createTestEvent();
        uint256 ticketPrice = 50e6; // From createTestEvent()
        
        // Mock USDC
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buy 4 tickets
        uint256[] memory seats = new uint256[](4);
        for (uint256 i = 0; i < 4; i++) {
            seats[i] = i + 1;
        }
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify host balance (4 tickets * 50 USDC = 200 USDC, host gets 99% = 198 USDC)
        uint256 totalPrice = ticketPrice * 4;
        uint256 protocolFee = (totalPrice * 100) / 10000;
        uint256 expectedBalance = totalPrice - protocolFee;
        assertEq(eventManager.getHostBalance(host), expectedBalance, "Host balance incorrect");
    }

    function test_GetHostBalance_ReturnsZeroAfterWithdrawal() public {
        uint256 eventId = createTestEvent();
        
        // Mock USDC for purchase and withdrawal
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transfer.selector),
            abi.encode(true)
        );
        
        // Buy tickets
        uint256[] memory seats = new uint256[](1);
        seats[0] = 1;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify balance exists
        assertTrue(eventManager.getHostBalance(host) > 0, "Should have balance before withdrawal");
        
        // Withdraw
        vm.prank(host);
        eventManager.withdrawHostBalance();
        
        // Verify balance is now 0
        assertEq(eventManager.getHostBalance(host), 0, "Balance should be 0 after withdrawal");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - getAvailableSeatsCount()
    // ============================================
    
    function test_GetAvailableSeatsCount_ReturnsFullCapacityForNewEvent() public {
        uint256 eventId = createTestEvent();
        // createTestEvent() creates event with capacity 100
        
        assertEq(eventManager.getAvailableSeatsCount(eventId), 100, "Should have 100 available seats");
    }

    function test_GetAvailableSeatsCount_DecreasesAfterSales() public {
        uint256 eventId = createTestEvent();
        
        // Mock USDC
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buy 7 tickets
        uint256[] memory seats = new uint256[](7);
        for (uint256 i = 0; i < 7; i++) {
            seats[i] = i + 1;
        }
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify available seats decreased
        assertEq(eventManager.getAvailableSeatsCount(eventId), 93, "Should have 93 available seats");
    }

    function test_GetAvailableSeatsCount_ReturnsZeroWhenSoldOut() public {
        // Create small event
        vm.prank(host);
        uint256 eventId = eventManager.createEvent(
            "Small Event",
            block.timestamp + 30 days,
            5,      // Only 5 seats
            10e6,
            5,
            "ipfs://QmSmallEvent/"
        );
        
        // Mock USDC
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buy all 5 seats
        uint256[] memory seats = new uint256[](5);
        for (uint256 i = 0; i < 5; i++) {
            seats[i] = i + 1;
        }
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify sold out
        assertEq(eventManager.getAvailableSeatsCount(eventId), 0, "Should be sold out (0 available)");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - getEventHost()
    // ============================================
    
    function test_GetEventHost_ReturnsCorrectHostAddress() public {
        // Create event
        uint256 eventId = createTestEvent();
        
        // Verify getEventHost returns correct host
        address returnedHost = eventManager.getEventHost(eventId);
        assertEq(returnedHost, host, "Should return correct host address");
    }

    function test_GetEventHost_ReturnsZeroAddressForNonExistentEvent() public {
        // Query non-existent event
        uint256 nonExistentEventId = 999;
        address returnedHost = eventManager.getEventHost(nonExistentEventId);
        
        // Should return address(0) for non-existent events
        assertEq(returnedHost, address(0), "Should return zero address for non-existent event");
    }

    function test_GetEventHost_WorksForMultipleEvents() public {
        // Create events from different hosts
        address host1 = makeAddr("host1");
        address host2 = makeAddr("host2");
        address host3 = makeAddr("host3");
        
        vm.prank(host1);
        uint256 eventId1 = eventManager.createEvent("Event 1", block.timestamp + 30 days, 100, 50e6, 10, "ipfs://QmEvent1/");
        
        vm.prank(host2);
        uint256 eventId2 = eventManager.createEvent("Event 2", block.timestamp + 30 days, 200, 75e6, 5, "ipfs://QmEvent2/");
        
        vm.prank(host3);
        uint256 eventId3 = eventManager.createEvent("Event 3", block.timestamp + 30 days, 50, 100e6, 3, "ipfs://QmEvent3/");
        
        // Verify each event returns correct host
        assertEq(eventManager.getEventHost(eventId1), host1, "Event 1 host incorrect");
        assertEq(eventManager.getEventHost(eventId2), host2, "Event 2 host incorrect");
        assertEq(eventManager.getEventHost(eventId3), host3, "Event 3 host incorrect");
    }

    // ============================================
    // VIEW FUNCTIONS TESTS - getEventTicketNFT()
    // ============================================
    
    function test_GetEventTicketNFT_ReturnsCorrectNFTAddress() public {
        // Create event
        uint256 eventId = createTestEvent();
        
        // Get NFT address via getEvent (reference)
        EventManager.Event memory eventData = eventManager.getEvent(eventId);
        address expectedNFT = eventData.ticketNFT;
        
        // Verify getEventTicketNFT returns same address
        address returnedNFT = eventManager.getEventTicketNFT(eventId);
        assertEq(returnedNFT, expectedNFT, "Should return correct TicketNFT address");
        assertTrue(returnedNFT != address(0), "TicketNFT address should not be zero");
    }

    function test_GetEventTicketNFT_ReturnsZeroAddressForNonExistentEvent() public {
        // Query non-existent event
        uint256 nonExistentEventId = 999;
        address returnedNFT = eventManager.getEventTicketNFT(nonExistentEventId);
        
        // Should return address(0) for non-existent events
        assertEq(returnedNFT, address(0), "Should return zero address for non-existent event");
    }

    function test_GetEventTicketNFT_EachEventHasUniqueNFTContract() public {
        // Create multiple events
        vm.startPrank(host);
        uint256 eventId1 = eventManager.createEvent("Event 1", block.timestamp + 30 days, 100, 50e6, 10, "ipfs://QmNFT1/");
        uint256 eventId2 = eventManager.createEvent("Event 2", block.timestamp + 30 days, 200, 75e6, 5, "ipfs://QmNFT2/");
        uint256 eventId3 = eventManager.createEvent("Event 3", block.timestamp + 30 days, 50, 100e6, 3, "ipfs://QmNFT3/");
        vm.stopPrank();
        
        // Get NFT addresses
        address nft1 = eventManager.getEventTicketNFT(eventId1);
        address nft2 = eventManager.getEventTicketNFT(eventId2);
        address nft3 = eventManager.getEventTicketNFT(eventId3);
        
        // Verify each event has unique NFT contract
        assertTrue(nft1 != nft2, "Event 1 and 2 should have different NFTs");
        assertTrue(nft1 != nft3, "Event 1 and 3 should have different NFTs");
        assertTrue(nft2 != nft3, "Event 2 and 3 should have different NFTs");
        
        // Verify all are valid addresses
        assertTrue(nft1 != address(0), "NFT 1 should be valid");
        assertTrue(nft2 != address(0), "NFT 2 should be valid");
        assertTrue(nft3 != address(0), "NFT 3 should be valid");
    }

    function test_GetEventTicketNFT_ConsistentWithGetEvent() public {
        // Create event
        uint256 eventId = createTestEvent();
        
        // Get NFT via both methods
        address nftViaGetEvent = eventManager.getEvent(eventId).ticketNFT;
        address nftViaGetter = eventManager.getEventTicketNFT(eventId);
        
        // Both methods should return same address
        assertEq(nftViaGetter, nftViaGetEvent, "Both methods should return identical NFT address");
    }

    // ============================================
    // PROTOCOL FEE TESTS - Withdrawal
    // ============================================

    function test_WithdrawProtocolFees_Success() public {
        uint256 eventId = createTestEvent();
        uint256 ticketPrice = 50e6;
        uint256[] memory seats = new uint256[](2);
        seats[0] = 1;
        seats[1] = 2;
        
        uint256 totalPrice = ticketPrice * 2;
        uint256 expectedProtocolFee = (totalPrice * 100) / 10000; // 1 USDC
        
        // Mock USDC for ticket purchase
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transferFrom.selector),
            abi.encode(true)
        );
        
        // Buyer purchases tickets
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        // Verify protocol balance
        assertEq(eventManager.getProtocolBalance(), expectedProtocolFee);
        
        // Mock USDC for withdrawal
        vm.mockCall(
            mockUSDC,
            abi.encodeWithSelector(IERC20.transfer.selector, protocolRecipient, expectedProtocolFee),
            abi.encode(true)
        );
        
        // Owner withdraws protocol fees
        vm.prank(owner);
        eventManager.withdrawProtocolFees();
        
        // Verify balance is now zero
        assertEq(eventManager.getProtocolBalance(), 0);
    }

    function test_WithdrawProtocolFees_RevertsIf_BalanceIsZero() public {
        vm.prank(owner);
        vm.expectRevert(EventManager.NoBalanceToWithdraw.selector);
        eventManager.withdrawProtocolFees();
    }

    function test_WithdrawProtocolFees_RevertsIf_CallerIsNotOwner() public {
        address nonOwner = makeAddr("nonOwner");
        vm.prank(nonOwner);
        vm.expectRevert();
        eventManager.withdrawProtocolFees();
    }

    function test_WithdrawProtocolFees_EmitsEvent() public {
        uint256 eventId = createTestEvent();
        uint256[] memory seats = new uint256[](1);
        seats[0] = 1;
        
        uint256 ticketPrice = 50e6;
        uint256 expectedFee = (ticketPrice * 100) / 10000;
        
        vm.mockCall(mockUSDC, abi.encodeWithSelector(IERC20.transferFrom.selector), abi.encode(true));
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
        
        vm.mockCall(mockUSDC, abi.encodeWithSelector(IERC20.transfer.selector), abi.encode(true));
        
        vm.expectEmit(true, false, false, true);
        emit ProtocolFeesWithdrawn(protocolRecipient, expectedFee);
        
        vm.prank(owner);
        eventManager.withdrawProtocolFees();
    }

    // ============================================
    // PROTOCOL FEE TESTS - Recipient Management
    // ============================================

    function test_SetProtocolFeeRecipient_Success() public {
        address newRecipient = makeAddr("newRecipient");
        
        vm.prank(owner);
        eventManager.setProtocolFeeRecipient(newRecipient);
        
        assertEq(eventManager.protocolFeeRecipient(), newRecipient);
    }

    function test_SetProtocolFeeRecipient_RevertsIf_ZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(EventManager.InvalidAddress.selector);
        eventManager.setProtocolFeeRecipient(address(0));
    }

    function test_SetProtocolFeeRecipient_RevertsIf_NotOwner() public {
        address nonOwner = makeAddr("nonOwner");
        vm.prank(nonOwner);
        vm.expectRevert();
        eventManager.setProtocolFeeRecipient(makeAddr("newRecipient"));
    }

    function test_SetProtocolFeeRecipient_EmitsEvent() public {
        address oldRecipient = eventManager.protocolFeeRecipient();
        address newRecipient = makeAddr("newRecipient");
        
        vm.expectEmit(true, true, false, false);
        emit ProtocolFeeRecipientUpdated(oldRecipient, newRecipient);
        
        vm.prank(owner);
        eventManager.setProtocolFeeRecipient(newRecipient);
    }

    // ============================================
    // PROTOCOL FEE TESTS - Fee Collection
    // ============================================

    function test_BuyTickets_EmitsProtocolFeesCollectedEvent() public {
        uint256 eventId = createTestEvent();
        uint256[] memory seats = new uint256[](1);
        seats[0] = 1;
        
        uint256 ticketPrice = 50e6;
        uint256 expectedFee = (ticketPrice * 100) / 10000;
        
        vm.mockCall(mockUSDC, abi.encodeWithSelector(IERC20.transferFrom.selector), abi.encode(true));
        
        vm.expectEmit(true, false, false, true);
        emit ProtocolFeesCollected(eventId, expectedFee);
        
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats);
    }

    function test_BuyTickets_ProtocolFeeAccumulates() public {
        uint256 eventId = createTestEvent();
        uint256 ticketPrice = 50e6;
        
        vm.mockCall(mockUSDC, abi.encodeWithSelector(IERC20.transferFrom.selector), abi.encode(true));
        
        // First purchase: 1 ticket
        uint256[] memory seats1 = new uint256[](1);
        seats1[0] = 1;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats1);
        
        uint256 expectedFee1 = (ticketPrice * 100) / 10000;
        assertEq(eventManager.getProtocolBalance(), expectedFee1);
        
        // Second purchase: 2 tickets
        uint256[] memory seats2 = new uint256[](2);
        seats2[0] = 2;
        seats2[1] = 3;
        vm.prank(buyer);
        eventManager.buyTickets(eventId, seats2);
        
        uint256 expectedFee2 = (ticketPrice * 2 * 100) / 10000;
        assertEq(eventManager.getProtocolBalance(), expectedFee1 + expectedFee2);
    }

}