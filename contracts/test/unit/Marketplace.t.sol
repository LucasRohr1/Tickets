// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Marketplace} from "../../src/Marketplace.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

// ============================================
// MOCK CONTRACTS
// ============================================

contract MockERC20 {
    string public name = "USD Coin";
    string public symbol = "USDC";
    uint8 public constant decimals = 6;
    
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    
    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }
    
    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(balanceOf[from] >= amount, "Insufficient balance");
        require(allowance[from][msg.sender] >= amount, "Insufficient allowance");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        allowance[from][msg.sender] -= amount;
        return true;
    }
}

contract MockEventManager {
    mapping(uint256 => address) public eventHosts;
    mapping(uint256 => address) public eventTicketNFTs;
    
    function setEventHost(uint256 eventId, address host) external {
        eventHosts[eventId] = host;
    }
    
    function setEventTicketNFT(uint256 eventId, address ticketNFT) external {
        eventTicketNFTs[eventId] = ticketNFT;
    }
    
    function getEventHost(uint256 eventId) external view returns (address) {
        return eventHosts[eventId];
    }
    
    function getEventTicketNFT(uint256 eventId) external view returns (address) {
        return eventTicketNFTs[eventId];
    }
}

contract MockTicketNFT {
    mapping(uint256 => address) public owners;
    mapping(uint256 => address) public approvals;
    
    function mint(address to, uint256 tokenId) external {
        owners[tokenId] = to;
    }
    
    function ownerOf(uint256 tokenId) external view returns (address) {
        return owners[tokenId];
    }
    
    function approve(address to, uint256 tokenId) external {
        approvals[tokenId] = to;
    }
    
    function getApproved(uint256 tokenId) external view returns (address) {
        return approvals[tokenId];
    }
    
    function isApprovedForAll(address, address) external pure returns (bool) {
        return false;
    }
    
    function transferFrom(address from, address to, uint256 tokenId) external {
        require(owners[tokenId] == from, "Not owner");
        owners[tokenId] = to;
        approvals[tokenId] = address(0);
    }
}

// ============================================
// TEST CONTRACT
// ============================================

contract MarketplaceTest is Test {
    Marketplace public implementation;
    Marketplace public marketplace;
    ERC1967Proxy public proxy;
    
    MockERC20 public usdc;
    MockEventManager public eventManager;
    MockTicketNFT public ticketNFT;
    
    // Use makeAddr for better tracing and debugging
    address public owner = makeAddr("owner");
    address public seller = makeAddr("seller");
    address public buyer = makeAddr("buyer");
    address public eventHost = makeAddr("eventHost");
    
    uint256 public constant EVENT_ID = 1;
    uint256 public constant TOKEN_ID = 1;
    uint256 public constant TICKET_PRICE = 100e6; // 100 USDC (6 decimals)
    
    function setUp() public {
        // Deploy mock contracts
        usdc = new MockERC20();
        eventManager = new MockEventManager();
        ticketNFT = new MockTicketNFT();
        
        // Deploy implementation
        implementation = new Marketplace();
        
        // Prepare initialize call
        bytes memory initData = abi.encodeWithSelector(
            Marketplace.initialize.selector,
            address(usdc),
            address(eventManager)
        );
        
        // Deploy proxy
        vm.prank(owner);
        proxy = new ERC1967Proxy(address(implementation), initData);
        
        // Wrap proxy with Marketplace interface
        marketplace = Marketplace(address(proxy));
        
        // Configure event manager
        eventManager.setEventHost(EVENT_ID, eventHost);
        eventManager.setEventTicketNFT(EVENT_ID, address(ticketNFT));
    }
    
    // ============================================
    // HELPER FUNCTIONS
    // ============================================
    
    /**
     * @notice Helper to create a valid listing
     * @return listingId The ID of the created listing
     */
    function _createListing() internal returns (uint256) {
        // Mint NFT to seller
        ticketNFT.mint(seller, TOKEN_ID);
        
        // Seller approves marketplace
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), TOKEN_ID);
        
        // Seller lists ticket
        vm.prank(seller);
        uint256 listingId = marketplace.listTicket(EVENT_ID, TOKEN_ID, TICKET_PRICE);
        
        return listingId;
    }
    
    // ============================================
    // CONSTRUCTOR TESTS
    // ============================================
    
    /**
     * @notice Test that constructor properly disables initializers
     * @dev Critical security test: implementation should not be initializable
     *      This prevents attacks on the implementation contract itself
     */
    function test_Constructor_DisablesInitializers() public {
        // Try to initialize the implementation directly (should fail)
        vm.expectRevert();
        implementation.initialize(address(usdc), address(eventManager));
    }
    
    /**
     * @notice Test that a fresh deployment has disabled initializers
     * @dev Verifies _disableInitializers() was called in constructor
     */
    function test_Constructor_NewDeploymentCannotBeInitialized() public {
        // Deploy a fresh implementation
        Marketplace freshImplementation = new Marketplace();
        
        // Attempt to initialize should revert
        vm.expectRevert();
        freshImplementation.initialize(address(usdc), address(eventManager));
    }
    
    // ============================================
    // INITIALIZE TESTS - Success Cases
    // ============================================
    
    /**
     * @notice Test successful initialization sets USDC address correctly
     */
    function test_Initialize_SetsUSDCAddress() public view {
        assertEq(address(marketplace.USDC()), address(usdc));
    }
    
    /**
     * @notice Test successful initialization sets EventManager address correctly
     */
    function test_Initialize_SetsEventManagerAddress() public view {
        assertEq(address(marketplace.eventManager()), address(eventManager));
    }
    
    /**
     * @notice Test successful initialization sets nextListingId to 1
     * @dev Listing IDs start at 1 (not 0) for clarity
     */
    function test_Initialize_SetsNextListingIdToOne() public view {
        assertEq(marketplace.nextListingId(), 1);
    }
    
    /**
     * @notice Test successful initialization sets owner correctly
     * @dev Owner is msg.sender of initialize call (proxy deployer in setUp)
     */
    function test_Initialize_SetsOwnerCorrectly() public view {
        assertEq(marketplace.owner(), owner);
    }
    
    /**
     * @notice Test initialization can only be called once
     * @dev OpenZeppelin's initializer modifier prevents double initialization
     */
    function test_Initialize_CanOnlyBeCalledOnce() public {
        // Try to initialize again (should fail)
        vm.expectRevert();
        marketplace.initialize(address(usdc), address(eventManager));
    }
    
    // ============================================
    // INITIALIZE TESTS - Error Cases
    // ============================================
    
    /**
     * @notice Test initialization reverts with zero address for USDC
     * @dev Input validation: USDC address cannot be address(0)
     */
    function test_Initialize_RevertsWithZeroUSDCAddress() public {
        // Deploy fresh implementation and proxy with invalid USDC
        Marketplace newImpl = new Marketplace();
        
        bytes memory initData = abi.encodeWithSelector(
            Marketplace.initialize.selector,
            address(0), // Invalid USDC address
            address(eventManager)
        );
        
        vm.expectRevert("Invalid USDC address");
        new ERC1967Proxy(address(newImpl), initData);
    }
    
    /**
     * @notice Test initialization reverts with zero address for EventManager
     * @dev Input validation: EventManager address cannot be address(0)
     */
    function test_Initialize_RevertsWithZeroEventManagerAddress() public {
        // Deploy fresh implementation and proxy with invalid EventManager
        Marketplace newImpl = new Marketplace();
        
        bytes memory initData = abi.encodeWithSelector(
            Marketplace.initialize.selector,
            address(usdc),
            address(0) // Invalid EventManager address
        );
        
        vm.expectRevert("Invalid EventManager address");
        new ERC1967Proxy(address(newImpl), initData);
    }
    
    // ============================================
    // BUY TICKET TESTS - Happy Path
    // ============================================
    
    /**
     * @notice Test successful ticket purchase
     * @dev Critical test: validates entire buy flow including payments and NFT transfer
     */
    function test_BuyTicket_SuccessfulPurchase() public {
        uint256 listingId = _createListing();
        
        // Give buyer USDC and approve marketplace
        usdc.mint(buyer, TICKET_PRICE);
        vm.prank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        // Calculate expected splits (10% host, 90% seller)
        uint256 expectedHostCut = (TICKET_PRICE * 1000) / 10000; // 10 USDC
        uint256 expectedSellerCut = TICKET_PRICE - expectedHostCut; // 90 USDC
        
        // Buy ticket
        vm.prank(buyer);
        marketplace.buyTicket(listingId);
        
        // Verify USDC transfers
        assertEq(usdc.balanceOf(eventHost), expectedHostCut, "Host should receive 10%");
        assertEq(usdc.balanceOf(seller), expectedSellerCut, "Seller should receive 90%");
        assertEq(usdc.balanceOf(buyer), 0, "Buyer should have spent all USDC");
        
        // Verify NFT transfer
        assertEq(ticketNFT.ownerOf(TOKEN_ID), buyer, "Buyer should own the NFT");
    }
    
    /**
     * @notice Test that listing status changes to Sold after purchase
     */
    function test_BuyTicket_ListingStatusChangeToSold() public {
        uint256 listingId = _createListing();
        
        // Setup buyer
        usdc.mint(buyer, TICKET_PRICE);
        vm.prank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        // Buy ticket
        vm.prank(buyer);
        marketplace.buyTicket(listingId);
        
        // Verify listing status changed to Sold
        (,,,,,, Marketplace.ListingStatus status) = marketplace.listings(listingId);
        assertEq(uint(status), uint(Marketplace.ListingStatus.Sold), "Status should be Sold");
    }
    
    // ============================================
    // BUY TICKET TESTS - Error Cases
    // ============================================
    
    /**
     * @notice Test that buying non-existent listing reverts
     * @dev Security: prevents buying from invalid listing IDs
     */
    function test_BuyTicket_RevertsIfListingDoesNotExist() public {
        uint256 invalidListingId = 999;
        
        vm.expectRevert(Marketplace.ListingDoesNotExist.selector);
        vm.prank(buyer);
        marketplace.buyTicket(invalidListingId);
    }
    
    /**
     * @notice Test that buyer cannot purchase their own listing
     * @dev Critical security test: prevents self-dealing
     */
    function test_BuyTicket_RevertsIfBuyerIsSeller() public {
        uint256 listingId = _createListing();
        
        // Seller tries to buy their own ticket
        usdc.mint(seller, TICKET_PRICE);
        vm.startPrank(seller);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        vm.expectRevert(Marketplace.CannotBuyOwnListing.selector);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    /**
     * @notice Test that buying already sold ticket reverts
     * @dev Prevents double-spending attacks
     */
    function test_BuyTicket_RevertsIfListingAlreadySold() public {
        uint256 listingId = _createListing();
        
        // First buyer purchases
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // Second buyer tries to purchase same listing
        address buyer2 = address(5);
        usdc.mint(buyer2, TICKET_PRICE);
        vm.startPrank(buyer2);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    /**
     * @notice Test that buying cancelled listing reverts
     */
    function test_BuyTicket_RevertsIfListingCancelled() public {
        uint256 listingId = _createListing();
        
        // Seller cancels listing
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        
        // Buyer tries to purchase
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    // ============================================
    // BUY TICKET TESTS - Payment Splits
    // ============================================
    
    /**
     * @notice Test that 10% commission goes to event host
     * @dev Critical: validates royalty distribution mechanism
     */
    function test_BuyTicket_HostReceives10PercentCommission() public {
        uint256 listingId = _createListing();
        
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // 10% of 100 USDC = 10 USDC
        uint256 expectedCommission = (TICKET_PRICE * 1000) / 10000;
        assertEq(usdc.balanceOf(eventHost), expectedCommission, "Host should receive exactly 10%");
    }
    
    /**
     * @notice Test that 90% goes to seller
     * @dev Critical: validates seller payout
     */
    function test_BuyTicket_SellerReceives90Percent() public {
        uint256 listingId = _createListing();
        
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // 90% of 100 USDC = 90 USDC
        uint256 hostCut = (TICKET_PRICE * 1000) / 10000;
        uint256 expectedSellerAmount = TICKET_PRICE - hostCut;
        assertEq(usdc.balanceOf(seller), expectedSellerAmount, "Seller should receive exactly 90%");
    }
    
    /**
     * @notice Test payment split with different price amounts
     * @dev Validates commission calculation accuracy with various prices
     */
    function test_BuyTicket_PaymentSplitWithDifferentPrices() public {
        // Test with 50 USDC
        uint256 customPrice = 50e6;
        
        ticketNFT.mint(seller, 2);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), 2);
        
        vm.prank(seller);
        uint256 listingId = marketplace.listTicket(EVENT_ID, 2, customPrice);
        
        usdc.mint(buyer, customPrice);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), customPrice);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        uint256 expectedHostCut = (customPrice * 1000) / 10000; // 5 USDC
        uint256 expectedSellerCut = customPrice - expectedHostCut; // 45 USDC
        
        assertEq(usdc.balanceOf(eventHost), expectedHostCut);
        assertEq(usdc.balanceOf(seller), expectedSellerCut);
    }
    
    // ============================================
    // BUY TICKET TESTS - Events
    // ============================================
    
    /**
     * @notice Test that TicketSold event is emitted correctly
     * @dev Validates event emission with correct parameters
     */
    function test_BuyTicket_EmitsTicketSoldEvent() public {
        uint256 listingId = _createListing();
        
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        uint256 expectedHostCut = (TICKET_PRICE * 1000) / 10000;
        uint256 expectedSellerCut = TICKET_PRICE - expectedHostCut;
        
        // Expect event emission
        vm.expectEmit(true, true, true, true);
        emit Marketplace.TicketSold(listingId, buyer, seller, TICKET_PRICE, expectedHostCut, expectedSellerCut);
        
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    // ============================================
    // BUY TICKET TESTS - Edge Cases
    // ============================================
    
    /**
     * @notice Test multiple consecutive purchases from different buyers
     * @dev Validates state management across multiple transactions
     */
    function test_BuyTicket_MultipleConsecutivePurchases() public {
        // Create 3 listings
        for(uint256 i = 1; i <= 3; i++) {
            ticketNFT.mint(seller, i);
            vm.prank(seller);
            ticketNFT.approve(address(marketplace), i);
            vm.prank(seller);
            marketplace.listTicket(EVENT_ID, i, TICKET_PRICE);
        }
        
        // Three different buyers purchase
        address buyer1 = makeAddr("buyer1");
        address buyer2 = makeAddr("buyer2");
        address buyer3 = makeAddr("buyer3");
        
        address[3] memory buyers = [buyer1, buyer2, buyer3];
        
        for(uint256 i = 0; i < 3; i++) {
            usdc.mint(buyers[i], TICKET_PRICE);
            vm.startPrank(buyers[i]);
            usdc.approve(address(marketplace), TICKET_PRICE);
            marketplace.buyTicket(i + 1);
            vm.stopPrank();
            
            // Verify each buyer owns their respective NFT
            assertEq(ticketNFT.ownerOf(i + 1), buyers[i], "Buyer should own NFT");
        }
        
        // Verify host received commission from all 3 sales
        uint256 expectedTotalCommission = ((TICKET_PRICE * 1000) / 10000) * 3;
        assertEq(usdc.balanceOf(eventHost), expectedTotalCommission, "Host should have 3x commission");
    }
    
    /**
     * @notice Test that commission calculation handles edge price of 1 USDC
     * @dev Smallest practical price (0.000001 USDC = 1 wei)
     */
    function test_BuyTicket_HandlesMinimumPrice() public {
        uint256 minPrice = 1e6; // 1 USDC
        
        ticketNFT.mint(seller, 4);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), 4);
        vm.prank(seller);
        uint256 listingId = marketplace.listTicket(EVENT_ID, 4, minPrice);
        
        usdc.mint(buyer, minPrice);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), minPrice);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // At 1 USDC: 10% = 0.1 USDC, 90% = 0.9 USDC
        uint256 expectedHostCut = (minPrice * 1000) / 10000; // 100000 (0.1 USDC)
        uint256 expectedSellerCut = minPrice - expectedHostCut; // 900000 (0.9 USDC)
        
        assertEq(usdc.balanceOf(eventHost), expectedHostCut);
        assertEq(usdc.balanceOf(seller), expectedSellerCut);
    }
    
    /**
     * @notice Test buyer with insufficient USDC balance
     * @dev Should revert during safeTransferFrom
     */
    function test_BuyTicket_RevertsWithInsufficientBalance() public {
        uint256 listingId = _createListing();
        
        // Buyer has less than needed
        usdc.mint(buyer, TICKET_PRICE - 1);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        vm.expectRevert("Insufficient balance");
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    /**
     * @notice Test buyer without sufficient approval
     * @dev Should revert during safeTransferFrom
     */
    function test_BuyTicket_RevertsWithInsufficientApproval() public {
        uint256 listingId = _createListing();
        
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        // Approve less than price
        usdc.approve(address(marketplace), TICKET_PRICE - 1);
        
        vm.expectRevert("Insufficient allowance");
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    // ============================================
    // CANCEL LISTING TESTS - Happy Path
    // ============================================
    
    /**
     * @notice Test successful listing cancellation
     * @dev Validates entire cancellation flow
     */
    function test_CancelListing_SuccessfulCancellation() public {
        uint256 listingId = _createListing();
        
        // Seller cancels their listing
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        
        // Verify listing status changed to Cancelled
        (,,,,,, Marketplace.ListingStatus status) = marketplace.listings(listingId);
        assertEq(uint(status), uint(Marketplace.ListingStatus.Cancelled), "Status should be Cancelled");
    }
    
    /**
     * @notice Test that seller retains NFT ownership after cancellation
     * @dev Critical: NFT should NOT be transferred during cancellation
     */
    function test_CancelListing_SellerRetainsNFTOwnership() public {
        uint256 listingId = _createListing();
        
        // Verify seller owns NFT before cancellation
        assertEq(ticketNFT.ownerOf(TOKEN_ID), seller, "Seller should own NFT before cancel");
        
        // Cancel listing
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        
        // Verify seller still owns NFT after cancellation
        assertEq(ticketNFT.ownerOf(TOKEN_ID), seller, "Seller should still own NFT after cancel");
    }
    
    /**
     * @notice Test that ListingCancelled event is emitted
     */
    function test_CancelListing_EmitsListingCancelledEvent() public {
        uint256 listingId = _createListing();
        
        // Expect event emission
        vm.expectEmit(true, true, false, true);
        emit Marketplace.ListingCancelled(listingId, seller);
        
        vm.prank(seller);
        marketplace.cancelListing(listingId);
    }
    
    /**
     * @notice Test that cancelled listing cannot be purchased
     * @dev Security: Prevents purchase of cancelled listings
     */
    function test_CancelListing_CannotBuyAfterCancellation() public {
        uint256 listingId = _createListing();
        
        // Seller cancels listing
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        
        // Buyer tries to purchase
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
    }
    
    // ============================================
    // CANCEL LISTING TESTS - Error Cases
    // ============================================
    
    /**
     * @notice Test that cancelling non-existent listing reverts
     */
    function test_CancelListing_RevertsIfListingDoesNotExist() public {
        uint256 invalidListingId = 999;
        
        vm.expectRevert(Marketplace.ListingDoesNotExist.selector);
        vm.prank(seller);
        marketplace.cancelListing(invalidListingId);
    }
    
    /**
     * @notice Test that only seller can cancel their listing
     * @dev Critical security test: prevents unauthorized cancellations
     */
    function test_CancelListing_RevertsIfCallerIsNotSeller() public {
        uint256 listingId = _createListing();
        
        // Someone else tries to cancel
        address attacker = makeAddr("attacker");
        vm.expectRevert(Marketplace.NotListingSeller.selector);
        vm.prank(attacker);
        marketplace.cancelListing(listingId);
    }
    
    /**
     * @notice Test that already sold listing cannot be cancelled
     */
    function test_CancelListing_RevertsIfListingAlreadySold() public {
        uint256 listingId = _createListing();
        
        // Buyer purchases the ticket
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // Seller tries to cancel (should fail)
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        vm.prank(seller);
        marketplace.cancelListing(listingId);
    }
    
    /**
     * @notice Test that already cancelled listing cannot be cancelled again
     * @dev Prevents double cancellation
     */
    function test_CancelListing_RevertsIfAlreadyCancelled() public {
        uint256 listingId = _createListing();
        
        // First cancellation succeeds
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        
        // Second cancellation fails
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        vm.prank(seller);
        marketplace.cancelListing(listingId);
    }
    
    /**
     * @notice Test multiple sellers can cancel their respective listings
     * @dev Validates isolation between different listings
     */
    function test_CancelListing_MultipleSellersCanCancelIndependently() public {
        // Create listings from two different sellers
        address seller2 = makeAddr("seller2");
        
        // Seller 1 creates listing
        uint256 listingId1 = _createListing();
        
        // Seller 2 creates listing
        ticketNFT.mint(seller2, 2);
        vm.prank(seller2);
        ticketNFT.approve(address(marketplace), 2);
        vm.prank(seller2);
        uint256 listingId2 = marketplace.listTicket(EVENT_ID, 2, TICKET_PRICE);
        
        // Seller 1 cancels their listing
        vm.prank(seller);
        marketplace.cancelListing(listingId1);
        
        // Verify listing 1 is cancelled
        (,,,,,, Marketplace.ListingStatus status1) = marketplace.listings(listingId1);
        assertEq(uint(status1), uint(Marketplace.ListingStatus.Cancelled));
        
        // Verify listing 2 is still active
        (,,,,,, Marketplace.ListingStatus status2) = marketplace.listings(listingId2);
        assertEq(uint(status2), uint(Marketplace.ListingStatus.Active));
        
        // Seller 2 can still cancel their listing
        vm.prank(seller2);
        marketplace.cancelListing(listingId2);
        
        // Verify listing 2 is now cancelled
        (,,,,,, Marketplace.ListingStatus status2After) = marketplace.listings(listingId2);
        assertEq(uint(status2After), uint(Marketplace.ListingStatus.Cancelled));
    }
    
    /**
     * @notice Test that seller can re-list NFT after cancellation
     * @dev Validates that cancellation doesn't lock the NFT
     */
    function test_CancelListing_SellerCanRelistAfterCancellation() public {
        uint256 listingId1 = _createListing();
        
        // Cancel first listing
        vm.prank(seller);
        marketplace.cancelListing(listingId1);
        
        // Seller still owns NFT and can re-list
        vm.startPrank(seller);
        ticketNFT.approve(address(marketplace), TOKEN_ID); // Re-approve
        uint256 listingId2 = marketplace.listTicket(EVENT_ID, TOKEN_ID, TICKET_PRICE * 2);
        vm.stopPrank();
        
        // Verify new listing is active
        (,,,,,, Marketplace.ListingStatus status) = marketplace.listings(listingId2);
        assertEq(uint(status), uint(Marketplace.ListingStatus.Active), "New listing should be active");
        
        // Verify it's a different listing ID
        assertNotEq(listingId1, listingId2, "Should be different listing IDs");
    }
    
    // ============================================
    // UPDATE LISTING PRICE TESTS - Happy Path
    // ============================================
    
    /**
     * @notice Test successful price update
     * @dev Validates entire price update flow
     */
    function test_UpdateListingPrice_SuccessfulUpdate() public {
        uint256 listingId = _createListing();
        uint256 newPrice = 200e6; // 200 USDC
        
        // Update price
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, newPrice);
        
        // Verify price was updated
        (,,,,, uint256 actualPrice,) = marketplace.listings(listingId);
        assertEq(actualPrice, newPrice, "Price should be updated");
    }
    
    /**
     * @notice Test that ListingPriceUpdated event is emitted correctly
     */
    function test_UpdateListingPrice_EmitsListingPriceUpdatedEvent() public {
        uint256 listingId = _createListing();
        uint256 newPrice = 200e6;
        
        // Expect event emission
        vm.expectEmit(true, false, false, true);
        emit Marketplace.ListingPriceUpdated(listingId, TICKET_PRICE, newPrice);
        
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, newPrice);
    }
    
    /**
     * @notice Test price can be updated multiple times
     * @dev Seller should be able to adjust price as many times as needed
     */
    function test_UpdateListingPrice_CanUpdateMultipleTimes() public {
        uint256 listingId = _createListing();
        
        // First update
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, 150e6);
        (,,,,, uint256 price1,) = marketplace.listings(listingId);
        assertEq(price1, 150e6);
        
        // Second update
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, 200e6);
        (,,,,, uint256 price2,) = marketplace.listings(listingId);
        assertEq(price2, 200e6);
        
        // Third update
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, 50e6);
        (,,,,, uint256 price3,) = marketplace.listings(listingId);
        assertEq(price3, 50e6);
    }
    
    // ============================================
    // UPDATE LISTING PRICE TESTS - Error Cases
    // ============================================
    
    /**
     * @notice Test that updating to zero price reverts
     * @dev Zero price is invalid
     */
    function test_UpdateListingPrice_RevertsWithZeroPrice() public {
        uint256 listingId = _createListing();
        
        vm.expectRevert(Marketplace.InvalidPrice.selector);
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, 0);
    }
    
    /**
     * @notice Test that updating non-existent listing reverts
     */
    function test_UpdateListingPrice_RevertsIfListingDoesNotExist() public {
        uint256 invalidListingId = 999;
        
        vm.expectRevert(Marketplace.ListingDoesNotExist.selector);
        vm.prank(seller);
        marketplace.updateListingPrice(invalidListingId, 200e6);
    }
    
    /**
     * @notice Test that only seller can update price
     * @dev Critical security test: prevents unauthorized price manipulation
     */
    function test_UpdateListingPrice_RevertsIfCallerIsNotSeller() public {
        uint256 listingId = _createListing();
        
        address attacker = makeAddr("attacker");
        vm.expectRevert(Marketplace.NotListingSeller.selector);
        vm.prank(attacker);
        marketplace.updateListingPrice(listingId, 200e6);
    }
    
    /**
     * @notice Test that sold listing cannot have price updated
     */
    function test_UpdateListingPrice_RevertsIfListingAlreadySold() public {
        uint256 listingId = _createListing();
        
        // Buyer purchases
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // Seller tries to update price
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, 200e6);
    }
    
    /**
     * @notice Test that cancelled listing cannot have price updated
     */
    function test_UpdateListingPrice_RevertsIfListingCancelled() public {
        uint256 listingId = _createListing();
        
        // Seller cancels
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        
        // Seller tries to update price
        vm.expectRevert(Marketplace.ListingNotActive.selector);
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, 200e6);
    }
    
    /**
     * @notice Test updating to minimum valid price (1 wei in USDC terms)
     */
    function test_UpdateListingPrice_AllowsMinimumPrice() public {
        uint256 listingId = _createListing();
        uint256 minPrice = 1; // Smallest non-zero value
        
        vm.prank(seller);
        marketplace.updateListingPrice(listingId, minPrice);
        
        (,,,,, uint256 price,) = marketplace.listings(listingId);
        assertEq(price, minPrice, "Should accept minimum price");
    }
    
    // ============================================
    // LIST TICKET TESTS
    // ============================================
    
    /**
     * @notice Test successful ticket listing with event emission
     * @dev Most important: validates core listing functionality
     */
    function test_ListTicket_SuccessfulListingWithEvent() public {
        // Setup
        ticketNFT.mint(seller, TOKEN_ID);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), TOKEN_ID);
        
        // Expect event
        vm.expectEmit(true, true, true, true);
        emit Marketplace.TicketListed(1, seller, EVENT_ID, TOKEN_ID, TICKET_PRICE);
        
        // List ticket
        vm.prank(seller);
        uint256 listingId = marketplace.listTicket(EVENT_ID, TOKEN_ID, TICKET_PRICE);
        
        // Verify listing was created correctly
        assertEq(listingId, 1, "First listing should have ID 1");
        (uint256 id, address sellerAddr, uint256 eventId, address nftAddr, uint256 tokenId, uint256 price, Marketplace.ListingStatus status) 
            = marketplace.listings(listingId);
        assertEq(id, listingId);
        assertEq(sellerAddr, seller);
        assertEq(eventId, EVENT_ID);
        assertEq(nftAddr, address(ticketNFT));
        assertEq(tokenId, TOKEN_ID);
        assertEq(price, TICKET_PRICE);
        assertEq(uint(status), uint(Marketplace.ListingStatus.Active));
    }
    
    /**
     * @notice Test that nextListingId increments correctly
     * @dev Critical for preventing listing ID collisions
     */
    function test_ListTicket_IncrementsNextListingId() public {
        assertEq(marketplace.nextListingId(), 1, "Should start at 1");
        
        // Create first listing
        ticketNFT.mint(seller, 1);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), 1);
        vm.prank(seller);
        uint256 listingId1 = marketplace.listTicket(EVENT_ID, 1, TICKET_PRICE);
        
        assertEq(listingId1, 1);
        assertEq(marketplace.nextListingId(), 2, "Should increment to 2");
        
        // Create second listing
        ticketNFT.mint(seller, 2);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), 2);
        vm.prank(seller);
        uint256 listingId2 = marketplace.listTicket(EVENT_ID, 2, TICKET_PRICE);
        
        assertEq(listingId2, 2);
        assertEq(marketplace.nextListingId(), 3, "Should increment to 3");
    }
    
    /**
     * @notice Test listing reverts with zero price
     */
    function test_ListTicket_RevertsWithZeroPrice() public {
        ticketNFT.mint(seller, TOKEN_ID);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), TOKEN_ID);
        
        vm.expectRevert(Marketplace.InvalidPrice.selector);
        vm.prank(seller);
        marketplace.listTicket(EVENT_ID, TOKEN_ID, 0);
    }
    
    /**
     * @notice Test listing reverts if caller doesn't own the ticket
     * @dev Security: prevents listing tickets you don't own
     */
    function test_ListTicket_RevertsIfNotOwner() public {
        ticketNFT.mint(seller, TOKEN_ID);
        
        address attacker = makeAddr("attacker");
        vm.expectRevert(Marketplace.NotTicketOwner.selector);
        vm.prank(attacker);
        marketplace.listTicket(EVENT_ID, TOKEN_ID, TICKET_PRICE);
    }
    
    /**
     * @notice Test listing reverts if ticket not approved
     * @dev Security: marketplace needs approval to transfer NFT
     */
    function test_ListTicket_RevertsIfNotApproved() public {
        ticketNFT.mint(seller, TOKEN_ID);
        // Don't approve marketplace
        
        vm.expectRevert(Marketplace.TicketNotApproved.selector);
        vm.prank(seller);
        marketplace.listTicket(EVENT_ID, TOKEN_ID, TICKET_PRICE);
    }
    
    /**
     * @notice Test listing reverts for non-existent event
     */
    function test_ListTicket_RevertsForNonExistentEvent() public {
        uint256 invalidEventId = 999;
        ticketNFT.mint(seller, TOKEN_ID);
        vm.prank(seller);
        ticketNFT.approve(address(marketplace), TOKEN_ID);
        
        vm.expectRevert(Marketplace.ListingDoesNotExist.selector);
        vm.prank(seller);
        marketplace.listTicket(invalidEventId, TOKEN_ID, TICKET_PRICE);
    }
    
    // ============================================
    // SET EVENT MANAGER TESTS
    // ============================================
    
    /**
     * @notice Test owner can update EventManager address
     * @dev Important for contract upgradeability
     */
    function test_SetEventManager_OwnerCanUpdate() public {
        address newEventManager = makeAddr("newEventManager");
        
        vm.expectEmit(true, true, false, true);
        emit Marketplace.EventManagerUpdated(address(eventManager), newEventManager);
        
        vm.prank(owner);
        marketplace.setEventManager(newEventManager);
        
        assertEq(address(marketplace.eventManager()), newEventManager);
    }
    
    /**
     * @notice Test non-owner cannot update EventManager
     * @dev Security: only owner can change critical addresses
     */
    function test_SetEventManager_RevertsIfNotOwner() public {
        address newEventManager = makeAddr("newEventManager");
        address attacker = makeAddr("attacker");
        
        vm.expectRevert();
        vm.prank(attacker);
        marketplace.setEventManager(newEventManager);
    }
    
    // ============================================
    // GET LISTING TESTS
    // ============================================
    
    /**
     * @notice Test getListing returns correct listing data
     */
    function test_GetListing_ReturnsCorrectData() public {
        uint256 listingId = _createListing();
        
        Marketplace.Listing memory listing = marketplace.getListing(listingId);
        
        assertEq(listing.listingId, listingId);
        assertEq(listing.seller, seller);
        assertEq(listing.eventId, EVENT_ID);
        assertEq(listing.ticketNFT, address(ticketNFT));
        assertEq(listing.tokenId, TOKEN_ID);
        assertEq(listing.price, TICKET_PRICE);
        assertEq(uint(listing.status), uint(Marketplace.ListingStatus.Active));
    }
    
    // ============================================
    // IS LISTING ACTIVE TESTS
    // ============================================
    
    /**
     * @notice Test isListingActive returns correct status
     */
    function test_IsListingActive_ReturnsCorrectStatus() public {
        uint256 listingId = _createListing();
        
        // Should be active initially
        assertTrue(marketplace.isListingActive(listingId), "Should be active");
        
        // Cancel and check again
        vm.prank(seller);
        marketplace.cancelListing(listingId);
        assertFalse(marketplace.isListingActive(listingId), "Should not be active after cancel");
    }

    // ============================================
    // RESALE TESTS - Verify No Protocol Fee
    // ============================================

    /**
     * @notice Verify that resales do NOT charge protocol fee
     * @dev Critical: Protocol fee only on primary sales, not resales
     */
    function test_BuyTicket_NoProtocolFeeOnResale() public {
        uint256 listingId = _createListing();
        
        usdc.mint(buyer, TICKET_PRICE);
        vm.startPrank(buyer);
        usdc.approve(address(marketplace), TICKET_PRICE);
        marketplace.buyTicket(listingId);
        vm.stopPrank();
        
        // Verify 100% of price goes to host (10%) and seller (90%)
        uint256 hostCut = (TICKET_PRICE * 1000) / 10000;
        uint256 sellerCut = TICKET_PRICE - hostCut;
        
        assertEq(usdc.balanceOf(eventHost), hostCut, "Host should receive 10%");
        assertEq(usdc.balanceOf(seller), sellerCut, "Seller should receive 90%");
        
        // Total distributed should equal ticket price (no protocol fee)
        assertEq(usdc.balanceOf(eventHost) + usdc.balanceOf(seller), TICKET_PRICE, 
            "100% should be distributed, no protocol fee on resales");
    }
    
}