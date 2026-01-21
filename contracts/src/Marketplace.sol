// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IEventManager} from "./interfaces/IEventManager.sol";
import {ITicketNFT} from "./interfaces/ITicketNFT.sol";

/**
 * @title Marketplace
 * @notice Secondary market for ticket resales with automated royalty distribution
 * @dev Enables users to list and buy tickets with 10% commission to original event host
 *      Uses UUPS upgradeable pattern - only owner can upgrade
 *      Reentrancy protection via CEI (Checks-Effects-Interactions) pattern
 */
contract Marketplace is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    using SafeERC20 for IERC20;

    // ============================================
    // CUSTOM ERRORS
    // ============================================

    /// @notice Thrown when trying to operate on a non-existent listing
    error ListingDoesNotExist();
    
    /// @notice Thrown when trying to buy an inactive listing (sold/cancelled)
    error ListingNotActive();
    
    /// @notice Thrown when listing price is zero
    error InvalidPrice();
    
    /// @notice Thrown when caller is not the owner of the ticket
    error NotTicketOwner();
    
    /// @notice Thrown when caller is not the listing creator
    error NotListingSeller();
    
    /// @notice Thrown when ticket is not approved for marketplace
    error TicketNotApproved();
    
    /// @notice Thrown when providing an invalid address (address(0))
    error InvalidAddress();
    
    /// @notice Thrown when buyer tries to purchase their own listing
    error CannotBuyOwnListing();

    // ============================================
    // ENUMS & STRUCTS
    // ============================================

    /**
     * @notice Listing status lifecycle
     * @dev Active: Listed and available for purchase
     *      Sold: Successfully sold to a buyer
     *      Cancelled: Seller cancelled the listing
     */
    enum ListingStatus {
        Active,
        Sold,
        Cancelled
    }

    /**
     * @notice Represents a ticket listing in the secondary market
     */
    struct Listing {
        uint256 listingId;      // Unique listing identifier
        address seller;         // Address of the ticket owner listing for resale
        uint256 eventId;        // ID of the event (from EventManager)
        address ticketNFT;      // Address of the TicketNFT contract
        uint256 tokenId;        // Seat number (NFT token ID)
        uint256 price;          // Resale price in USDC (6 decimals)
        ListingStatus status;   // Current status of the listing
    }

    // ============================================
    // EVENTS
    // ============================================

    /// @notice Emitted when a ticket is listed for resale
    event TicketListed(
        uint256 indexed listingId,
        address indexed seller,
        uint256 indexed eventId,
        uint256 tokenId,
        uint256 price
    );

    /// @notice Emitted when a listed ticket is purchased
    event TicketSold(
        uint256 indexed listingId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        uint256 hostCut,
        uint256 sellerCut
    );

    /// @notice Emitted when a seller cancels their listing
    event ListingCancelled(
        uint256 indexed listingId,
        address indexed seller
    );

    /// @notice Emitted when EventManager address is updated
    event EventManagerUpdated(
        address indexed oldEventManager,
        address indexed newEventManager
    );

    /// @notice Emitted when a listing price is updated
    event ListingPriceUpdated(
        uint256 indexed listingId,
        uint256 oldPrice,
        uint256 newPrice
    );

    // ============================================
    // STATE VARIABLES
    // ============================================

    /// @notice USDC token contract for payments
    IERC20 public USDC;

    /// @notice EventManager contract to fetch event host addresses
    IEventManager public eventManager;

    /// @notice Counter for generating unique listing IDs
    uint256 public nextListingId;

    /// @notice Mapping of listing ID to Listing struct
    mapping(uint256 => Listing) public listings;

    // ============================================
    // CONSTRUCTOR
    // ============================================

    /**
     * @notice Constructor to disable initializers in implementation contract
     * @dev Prevents initialization of the implementation contract itself
     *      This is a critical security measure for UUPS upgradeable contracts
     *      Only the proxy can call initialize(), not the implementation
     * @custom:oz-upgrades-unsafe-allow constructor
     */
    constructor() {
        _disableInitializers();
    }

    // ============================================
    // INITIALIZATION
    // ============================================

    /**
     * @notice Initializes the Marketplace contract (UUPS pattern)
     * @dev Replaces constructor for upgradeable contracts
     * @param _usdc Address of USDC token contract
     * @param _eventManager Address of EventManager contract
     */
    function initialize(
        address _usdc,
        address _eventManager
    ) external initializer {
        // Input validation
        require(_usdc != address(0), "Invalid USDC address");
        require(_eventManager != address(0), "Invalid EventManager address");

        // Initialize inherited contracts
        __Ownable_init(msg.sender);

        // Set state variables
        USDC = IERC20(_usdc);
        eventManager = IEventManager(_eventManager);
        nextListingId = 1; // Start listing IDs at 1
    }

    // ============================================
    // CORE FUNCTIONS - Listing Management
    // ============================================

    /**
     * @notice Lists a ticket for resale on the secondary market
     * @dev Seller must own the ticket and approve marketplace before calling
     *      Gas optimized: cached reads, single loop validation
     * @param _eventId ID of the event (from EventManager)
     * @param _tokenId Token ID of the ticket (seat number)
     * @param _price Resale price in USDC (6 decimals)
     * @return listingId The unique identifier for the created listing
     */
    function listTicket(
        uint256 _eventId,
        uint256 _tokenId,
        uint256 _price
    ) external returns (uint256) {
        // Validate price
        if (_price == 0) revert InvalidPrice();
        
        // Get TicketNFT contract address from EventManager
        address ticketNFTAddress = eventManager.getEventTicketNFT(_eventId);
        if (ticketNFTAddress == address(0)) revert ListingDoesNotExist();
        
        // Cache NFT contract interface
        ITicketNFT ticketNFT = ITicketNFT(ticketNFTAddress);
        
        // Validate caller owns the ticket
        if (ticketNFT.ownerOf(_tokenId) != msg.sender) revert NotTicketOwner();
        
        // Validate ticket is approved for marketplace
        if (ticketNFT.getApproved(_tokenId) != address(this) && 
            !ticketNFT.isApprovedForAll(msg.sender, address(this))) {
            revert TicketNotApproved();
        }
        
        // Generate unique listing ID
        uint256 listingId = nextListingId;
        
        // Create listing struct
        listings[listingId] = Listing({
            listingId: listingId,
            seller: msg.sender,
            eventId: _eventId,
            ticketNFT: ticketNFTAddress,
            tokenId: _tokenId,
            price: _price,
            status: ListingStatus.Active
        });
        
        // Increment counter (unchecked: overflow impossible in practice)
        unchecked {
            ++nextListingId;
        }
        
        // Emit listing event
        emit TicketListed(listingId, msg.sender, _eventId, _tokenId, _price);
        
        return listingId;
    }

    /**
     * @notice Purchases a listed ticket from the secondary market
     * @dev Distributes payment: 10% to event host, 90% to seller
     *      Follows CEI pattern (Checks-Effects-Interactions) for reentrancy protection
     *      Uses basis points (1000/10000 = 10%) to avoid floating point arithmetic
     * @param _listingId The unique identifier of the listing to purchase
     */
    function buyTicket(uint256 _listingId) external {
        // CHECKS: Load listing (fails if doesn't exist with default empty struct)
        Listing storage listing = listings[_listingId];
        
        // Validate listing exists (check non-zero seller address)
        if (listing.seller == address(0)) revert ListingDoesNotExist();
        
        // Validate listing is active
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        
        // Validate buyer is not the seller
        if (msg.sender == listing.seller) revert CannotBuyOwnListing();
        
        // EFFECTS: Update listing status before external calls (reentrancy protection)
        listing.status = ListingStatus.Sold;
        
        // Cache values for gas optimization and event emission
        uint256 price = listing.price;
        address seller = listing.seller;
        uint256 eventId = listing.eventId;
        uint256 tokenId = listing.tokenId;
        
        // Calculate commission splits using basis points (avoids decimals)
        // 10% to host = 1000 basis points out of 10000
        uint256 hostCut = (price * 1000) / 10000;
        uint256 sellerCut = price - hostCut; // Safer than calculating percentage
        
        // Get event host for commission payment
        address eventHost = eventManager.getEventHost(eventId);
        if (eventHost == address(0)) revert InvalidAddress();
        
        // INTERACTIONS: External calls after state changes (CEI pattern)
        // Transfer USDC: 10% commission to event host
        USDC.safeTransferFrom(msg.sender, eventHost, hostCut);
        
        // Transfer USDC: 90% to seller
        USDC.safeTransferFrom(msg.sender, seller, sellerCut);
        
        // Transfer NFT from seller to buyer
        ITicketNFT(listing.ticketNFT).transferFrom(seller, msg.sender, tokenId);
        
        // Emit sale event
        emit TicketSold(_listingId, msg.sender, seller, price, hostCut, sellerCut);
    }

    /**
     * @notice Allows seller to cancel their active listing
     * @dev Only the original seller can cancel their own listing
     *      Listing must be in Active status to be cancelled
     *      Does not transfer NFT - seller retains ownership
     * @param _listingId The unique identifier of the listing to cancel
     */
    function cancelListing(uint256 _listingId) external {
        // Load listing from storage
        Listing storage listing = listings[_listingId];
        
        // Validate listing exists
        if (listing.seller == address(0)) revert ListingDoesNotExist();
        
        // Validate listing is active
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        
        // Validate caller is the seller
        if (msg.sender != listing.seller) revert NotListingSeller();
        
        // Update listing status to cancelled
        listing.status = ListingStatus.Cancelled;
        
        // Emit cancellation event
        emit ListingCancelled(_listingId, msg.sender);
    }

    /**
     * @notice Allows seller to update the price of their active listing
     * @dev Seller can adjust price without cancelling and re-listing
     *      Saves gas compared to cancel + list flow
     * @param _listingId The unique identifier of the listing to update
     * @param _newPrice The new resale price in USDC (6 decimals)
     */
    function updateListingPrice(uint256 _listingId, uint256 _newPrice) external {
        // Validate new price
        if (_newPrice == 0) revert InvalidPrice();
        
        // Load listing from storage
        Listing storage listing = listings[_listingId];
        
        // Validate listing exists
        if (listing.seller == address(0)) revert ListingDoesNotExist();
        
        // Validate listing is active
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        
        // Validate caller is the seller
        if (msg.sender != listing.seller) revert NotListingSeller();
        
        // Cache old price for event
        uint256 oldPrice = listing.price;
        
        // Update price
        listing.price = _newPrice;
        
        // Emit price update event
        emit ListingPriceUpdated(_listingId, oldPrice, _newPrice);
    }

    // ============================================
    // ADMIN FUNCTIONS
    // ============================================

    /**
     * @notice Updates the EventManager contract address
     * @dev Only owner can call - useful if EventManager is upgraded
     * @param _newEventManager Address of the new EventManager contract
     */
    function setEventManager(address _newEventManager) external onlyOwner {
        if (_newEventManager == address(0)) revert InvalidAddress();
        
        address oldEventManager = address(eventManager);
        eventManager = IEventManager(_newEventManager);
        
        emit EventManagerUpdated(oldEventManager, _newEventManager);
    }

    // ============================================
    // VIEW FUNCTIONS
    // ============================================

    /**
     * @notice Returns the full listing details
     * @dev Reverts if listing doesn't exist
     * @param _listingId The listing ID to query
     * @return Listing struct with all details
     */
    function getListing(uint256 _listingId) external view returns (Listing memory) {
        Listing memory listing = listings[_listingId];
        if (listing.seller == address(0)) revert ListingDoesNotExist();
        return listing;
    }

    /**
     * @notice Checks if a listing is currently active
     * @param _listingId The listing ID to check
     * @return True if listing exists and is active
     */
    function isListingActive(uint256 _listingId) external view returns (bool) {
        Listing memory listing = listings[_listingId];
        return listing.seller != address(0) && listing.status == ListingStatus.Active;
    }

    // ============================================
    // UUPS UPGRADE AUTHORIZATION
    // ============================================

    /**
     * @notice Authorizes contract upgrades
     * @dev Only owner can upgrade - required by UUPS pattern
     * @param newImplementation Address of new implementation contract
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
