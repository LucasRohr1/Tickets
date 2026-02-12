// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {TicketNFT} from "./TicketNFT.sol";
import {ITicketNFT} from "./interfaces/ITicketNFT.sol";

/**
 * @title EventManager
 * @notice Main orchestrator for Web3 ticketing platform
 * @dev Manages event creation, primary ticket sales, and revenue tracking
 *      Uses UUPS upgradeable pattern - only owner can upgrade
 *      Reentrancy protection via CEI (Checks-Effects-Interactions) pattern
 */
contract EventManager is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    using SafeERC20 for IERC20;

    // ============================================
    // CUSTOM ERRORS
    // ============================================

    /// @notice Thrown when trying to operate on a non-existent event
    error EventDoesNotExist();
    
    /// @notice Thrown when trying to buy tickets for an inactive event
    error EventNotActive();
    
    /// @notice Thrown when ticket quantity is invalid (0 or exceeds capacity)
    error InvalidTicketQuantity();
    
    /// @notice Thrown when user tries to purchase more than maxTicketsPerUser
    error ExceedsMaxTicketsPerUser();
    
    /// @notice Thrown when seat number is out of valid range
    error InvalidSeatNumber();
    
    /// @notice Thrown when trying to purchase an already sold seat
    error SeatAlreadySold();
    
    /// @notice Thrown when an event's host is trying to withdraw with zero balance
    error NoBalanceToWithdraw();
    
    /// @notice Thrown when providing an invalid address (address(0))
    error InvalidAddress();

    // ============================================
    // STRUCTS
    // ============================================

    /**
     * @notice Represents an event with its metadata and state
     */
    struct Event {
        uint256 eventId;           // Unique event identifier
        address host;              // Event organizer/host
        string name;               // Event name (e.g., "Rock Concert 2026")
        uint256 eventDate;         // Unix timestamp of event date
        uint256 capacity;          // Total seats available
        uint256 ticketPrice;       // Price per ticket in USDC (6 decimals)
        uint256 maxTicketsPerUser; // Max tickets one user can buy
        address ticketNFT;         // Address of deployed TicketNFT contract
        bool isActive;             // Whether event is active
        uint256 ticketsSold;       // Number of tickets sold
    }

    // ============================================
    // STATE VARIABLES
    // ============================================

    /// @notice USDC token contract for payments
    IERC20 public USDC;

    /// @notice Address of the Marketplace contract
    address public marketplace;

    /// @notice Base URI for IPFS metadata
    string public baseTokenURI;

    /// @notice Counter for generating unique event IDs
    uint256 public nextEventId;

    /// @notice Mapping of event ID to Event struct
    mapping(uint256 => Event) public events;

    /// @notice Tracks occupied seats: eventId => seatNumber => isOccupied
    /// @dev Default value (false) means seat is available, true means occupied
    mapping(uint256 => mapping(uint256 => bool)) public seatOccupied;

    /// @notice Tracks tickets purchased per user: eventId => user => ticketCount
    mapping(uint256 => mapping(address => uint256)) public userTicketCount;

    /// @notice Tracks withdrawable USDC balance per host
    mapping(address => uint256) public hostBalance;

    /// @notice Address that receives protocol fees (1% of primary sales)
    address public protocolFeeRecipient;

    /// @notice Accumulated protocol fees in USDC awaiting withdrawal
    uint256 public protocolBalance;

    /// @notice Protocol fee in basis points (100 = 1%, 10000 = 100%)
    /// @dev Immutable constant for gas optimization and transparency
    uint256 public constant PROTOCOL_FEE_BPS = 100; // 1%

    // ============================================
    // EVENTS
    // ============================================

    /// @notice Emitted when a new event is created
    event EventCreated(
        uint256 indexed eventId,
        address indexed host,
        string name,
        uint256 eventDate,
        uint256 capacity,
        uint256 ticketPrice,
        address ticketNFT
    );

    /// @notice Emitted when tickets are purchased
    event TicketsPurchased(
        uint256 indexed eventId,
        address indexed buyer,
        uint256[] seatNumbers,
        uint256 totalPrice
    );

    /// @notice Emitted when a host withdraws their balance
    event HostWithdrawal(
        address indexed host,
        uint256 amount
    );

    /// @notice Emitted when marketplace address is updated
    event MarketplaceUpdated(
        address indexed oldMarketplace,
        address indexed newMarketplace
    );

    /// @notice Emitted when base token URI is updated
    event BaseTokenURIUpdated(
        string newBaseURI
    );

    /// @notice Emitted when protocol fees are collected from a ticket purchase
    event ProtocolFeesCollected(
        uint256 indexed eventId,
        uint256 feeAmount
    );

    /// @notice Emitted when protocol withdraws accumulated fees
    event ProtocolFeesWithdrawn(
        address indexed recipient,
        uint256 amount
    );

    /// @notice Emitted when protocol fee recipient address is updated
    event ProtocolFeeRecipientUpdated(
        address indexed oldRecipient,
        address indexed newRecipient
    );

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
     * @notice Initializes the EventManager contract (UUPS pattern)
     * @dev Replaces constructor for upgradeable contracts
     * @param _usdc Address of USDC token contract
     * @param _marketplace Address of Marketplace contract
     * @param _baseTokenURI Base URI for IPFS metadata
     * @param _protocolFeeRecipient Address that receives protocol fees (1% of primary sales)
     */
    function initialize(
        address _usdc,
        address _marketplace,
        string memory _baseTokenURI,
        address _protocolFeeRecipient
    ) external initializer {
        // Input validation
        require(_usdc != address(0), "Invalid USDC address");
        // Allow address(0) initially, will be set later via updateMarketplace
        // require(_marketplace != address(0), "Invalid Marketplace address");
        require(_protocolFeeRecipient != address(0), "Invalid protocol fee recipient");
        require(bytes(_baseTokenURI).length > 0, "Base URI cannot be empty");

        // Initialize inherited contracts
        __Ownable_init(msg.sender);

        // Set state variables
        USDC = IERC20(_usdc);
        marketplace = _marketplace;
        baseTokenURI = _baseTokenURI;
        protocolFeeRecipient = _protocolFeeRecipient;
        nextEventId = 1; // Start event IDs at 1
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

    // ============================================
    // EVENT MANAGEMENT
    // ============================================

    /**
     * @notice Creates a new event and deploys a dedicated TicketNFT contract
     * @dev Deploys a new TicketNFT instance using direct deployment pattern
     * @param _name Name of the event (e.g., "Rock Concert 2026")
     * @param _eventDate Unix timestamp of when the event occurs
     * @param _capacity Total number of seats available
     * @param _ticketPrice Price per ticket in USDC (6 decimals)
     * @param _maxTicketsPerUser Maximum tickets one user can purchase
     * @return eventId The unique identifier for the created event
     */
    function createEvent(
        string memory _name,
        uint256 _eventDate,
        uint256 _capacity,
        uint256 _ticketPrice,
        uint256 _maxTicketsPerUser
    ) external returns (uint256) {
        
        require(bytes(_name).length > 0, "Event name cannot be empty");
        require(_eventDate > block.timestamp, "Event date must be in the future");
        require(_capacity > 0, "Capacity must be greater than 0");
        require(_ticketPrice > 0, "Ticket price must be greater than 0");
        require(_maxTicketsPerUser > 0 && _maxTicketsPerUser <= _capacity, "Invalid max tickets per user");
        
        // Generate unique event ID
        uint256 eventId = nextEventId++;

        // Generate unique symbol for TicketNFT collection
        string memory symbol = string(abi.encodePacked("EVT", Strings.toString(eventId)));

        // Deploy new TicketNFT contract for this event
        TicketNFT ticketNFT = new TicketNFT(
            string(abi.encodePacked(_name, " Tickets")), // name: "Rock Concert 2026 Tickets"
            symbol,                                       // symbol: "EVT1", "EVT2", etc.
            address(this),                                // eventManager address
            marketplace,                                  // marketplace address
            eventId,                                      // event ID
            baseTokenURI,                                 // IPFS base URI
            _name                                         // event name
        );

        // Store event data
        events[eventId] = Event({
            eventId: eventId,
            host: msg.sender,
            name: _name,
            eventDate: _eventDate,
            capacity: _capacity,
            ticketPrice: _ticketPrice,
            maxTicketsPerUser: _maxTicketsPerUser,
            ticketNFT: address(ticketNFT),
            isActive: true,
            ticketsSold: 0
        });

        // Note: No need to initialize seats - using lazy initialization pattern
        // Default mapping value (false) means seat is available
        // Seats are marked as occupied (true) only when purchased
        
        // EVENT EMISSION
        emit EventCreated(
            eventId,
            msg.sender,
            _name,
            _eventDate,
            _capacity,
            _ticketPrice,
            address(ticketNFT)
        );

        return eventId;
    }

    /**
     * @notice Purchase tickets for an event
     * @dev Transfers USDC from buyer and mints TicketNFT(s)
     *      Protected against reentrancy via CEI pattern: state changes before external calls
     * @param _eventId ID of the event to buy tickets for
     * @param _seatNumbers Array of seat numbers to purchase (e.g., [1, 5, 42])
     */
    function buyTickets(
        uint256 _eventId,
        uint256[] calldata _seatNumbers
    ) external {
        
        // Gas Optimization: Cache array length
        uint256 length = _seatNumbers.length;
        
        // Gas Optimization: Cheap validation first (fail-fast)
        if (length == 0) revert InvalidTicketQuantity();
        
        // Load event from storage
        Event storage eventData = events[_eventId];
        
        // Gas Optimization: Check existence before other storage reads
        if (eventData.host == address(0)) revert EventDoesNotExist();
        if (!eventData.isActive) revert EventNotActive();
        
        // Validate ticket quantity doesn't exceed capacity
        if (length > eventData.capacity) revert InvalidTicketQuantity();
        
        // Validate user doesn't exceed max tickets per user
        uint256 currentUserTickets = userTicketCount[_eventId][msg.sender];
        if (currentUserTickets + length > eventData.maxTicketsPerUser) {
            revert ExceedsMaxTicketsPerUser();
        }
        
        // Gas Optimization: Cache storage variables
        // Read once from storage, use multiple times from memory
        uint256 capacity = eventData.capacity;
        uint256 ticketPrice = eventData.ticketPrice;
        address ticketNFT = eventData.ticketNFT;
        address host = eventData.host;
        
        // The seatOccupied mapping naturally detects duplicates
        for (uint256 i = 0; i < length; ) {
            uint256 seatNumber = _seatNumbers[i];
            
            // Validate seat number is within valid range
            if (seatNumber == 0 || seatNumber > capacity) revert InvalidSeatNumber();
            
            // Validate seat is available (also catches duplicates in same tx)
            if (seatOccupied[_eventId][seatNumber]) revert SeatAlreadySold();
            
            // Mark seat as occupied
            seatOccupied[_eventId][seatNumber] = true;
            
            // Mint ticket NFT to buyer (tokenId = seat number)
            ITicketNFT(ticketNFT).mint(msg.sender, seatNumber);
            
            // Gas Optimization: Unchecked increment (safe in loops)
            unchecked {
                ++i;
            }
        }
        
        // Update counters
        eventData.ticketsSold += length;
        userTicketCount[_eventId][msg.sender] += length;
        
        // Calculate total price
        uint256 totalPrice = ticketPrice * length;
        
        // Calculate protocol fee (1%) and host payment (99%)
        // Using basis points: 1% = 100/10000
        uint256 protocolFee = (totalPrice * PROTOCOL_FEE_BPS) / 10000;
        uint256 hostPayment = totalPrice - protocolFee;
        
        // Credit balances (Effects before Interactions - CEI pattern)
        protocolBalance += protocolFee;
        hostBalance[host] += hostPayment;
        
        // Transfer USDC from buyer to contract (Interactions last)
        USDC.safeTransferFrom(msg.sender, address(this), totalPrice);
        
        // Emit purchase event
        emit TicketsPurchased(_eventId, msg.sender, _seatNumbers, totalPrice);
        
        // Emit protocol fee collection event
        emit ProtocolFeesCollected(_eventId, protocolFee);
    }

    // ============================================
    // WITHDRAWAL FUNCTIONS
    // ============================================

    /**
     * @notice Allows event hosts to withdraw their accumulated USDC balance
     * @dev Uses pull pattern for security. Protected against reentrancy via CEI pattern:
     *      Balance is reset to 0 BEFORE external USDC transfer (Effects → Interactions)
     *      Gas optimized: cached balance read, custom errors
     */
    function withdrawHostBalance() external {
        // Gas Optimization: Cache storage read
        uint256 amount = hostBalance[msg.sender];
        
        // Validate balance exists (Checks)
        if (amount == 0) revert NoBalanceToWithdraw();
        
        // Reset balance BEFORE transfer (Effects - reentrancy protection)
        hostBalance[msg.sender] = 0;
        
        // Transfer USDC to host (Interactions - external call last)
        USDC.safeTransfer(msg.sender, amount);
        
        // Emit withdrawal event
        emit HostWithdrawal(msg.sender, amount);
    }

    /**
     * @notice Allows protocol owner to withdraw accumulated fees
     * @dev Only owner can call. Uses pull pattern with CEI for security
     *      Follows same security pattern as withdrawHostBalance
     */
    function withdrawProtocolFees() external onlyOwner {
        uint256 amount = protocolBalance;
        
        if (amount == 0) revert NoBalanceToWithdraw();
        
        // Reset balance BEFORE transfer (reentrancy protection)
        protocolBalance = 0;
        
        // Transfer to protocol fee recipient
        USDC.safeTransfer(protocolFeeRecipient, amount);
        
        emit ProtocolFeesWithdrawn(protocolFeeRecipient, amount);
    }

    // ============================================
    // ADMIN FUNCTIONS
    // ============================================

    /**
     * @notice Updates the marketplace contract address
     * @dev Only owner can call. Needed for marketplace upgrades
     * @param _newMarketplace New marketplace contract address
     */
    function updateMarketplace(address _newMarketplace) external onlyOwner {
        // Validate address
        if (_newMarketplace == address(0)) revert InvalidAddress();
    
        address oldMarketplace = marketplace;
        
        // Update marketplace address
        marketplace = _newMarketplace;
        emit MarketplaceUpdated(oldMarketplace, _newMarketplace);
    }

    /**
     * @notice Updates the base URI for IPFS metadata
     * @dev Only owner can call. Useful if migrating IPFS hosting
     * @param _newBaseURI New IPFS base URI (e.g., "ipfs://QmNewCID/")
     */
    function setBaseTokenURI(string memory _newBaseURI) external onlyOwner {
        // Validate URI is not empty
        if (bytes(_newBaseURI).length == 0) revert InvalidAddress();
        
        // Update base URI
        baseTokenURI = _newBaseURI;
        
        // Emit update event
        emit BaseTokenURIUpdated(_newBaseURI);
    }

    /**
     * @notice Updates the protocol fee recipient address
     * @dev Only owner can call. Useful if protocol changes treasury address
     * @param _newRecipient New protocol fee recipient address
     */
    function setProtocolFeeRecipient(address _newRecipient) external onlyOwner {
        if (_newRecipient == address(0)) revert InvalidAddress();
        
        address oldRecipient = protocolFeeRecipient;
        protocolFeeRecipient = _newRecipient;
        
        emit ProtocolFeeRecipientUpdated(oldRecipient, _newRecipient);
    }

    // ============================================
    // VIEW FUNCTIONS (Frontend Helpers)
    // ============================================

    /**
     * @notice Returns complete event information
     * @dev Helper function for frontend 
     * @param _eventId The event ID to query
     * @return Event struct with all event data
     */
    function getEvent(uint256 _eventId) external view returns (Event memory) {
        return events[_eventId];
    }

    /**
     * @notice Checks if a specific seat is available for purchase
     * @dev Gas efficient: single storage read, returns inverted value
     * @param _eventId The event ID
     * @param _seatNumber The seat number to check
     * @return True if seat is available, false if occupied
     */
    function isSeatAvailable(uint256 _eventId, uint256 _seatNumber) 
        external 
        view 
        returns (bool) 
    {
        return !seatOccupied[_eventId][_seatNumber];
    }

    /**
     * @notice Returns the number of tickets a user has purchased for an event
     * @dev Helper function for frontend to check user's ticket count
     * @param _eventId The event ID
     * @param _user The user address to query
     * @return Number of tickets purchased by the user
     */
    function getUserTicketCount(uint256 _eventId, address _user) 
        external 
        view 
        returns (uint256) 
    {
        return userTicketCount[_eventId][_user];
    }

    /**
     * @notice Returns the withdrawable USDC balance for a host
     * @dev Helper function for frontend 
     * @param _host The host address to query
     * @return USDC balance available for withdrawal (6 decimals)
     */
    function getHostBalance(address _host) external view returns (uint256) {
        return hostBalance[_host];
    }

    /**
     * @notice Returns the number of available seats remaining for an event
     * @dev Gas efficient: calculated from stored values without iteration
     * @param _eventId The event ID
     * @return Number of seats still available for purchase
     */
    function getAvailableSeatsCount(uint256 _eventId) 
        external 
        view 
        returns (uint256) 
    {
        Event storage eventData = events[_eventId];
        return eventData.capacity - eventData.ticketsSold;
    }

    /**
     * @notice Returns the host address of a specific event
     * @dev Used by Marketplace to send 10% commission to original event host
     *      Gas efficient: single storage read
     * @param _eventId The event ID to query
     * @return Host address (address(0) if event doesn't exist)
     */
    function getEventHost(uint256 _eventId) external view returns (address) {
        return events[_eventId].host;
    }

    /**
     * @notice Returns the TicketNFT contract address for a specific event
     * @dev Used by Marketplace for validation and NFT transfers
     *      Gas efficient: single storage read
     * @param _eventId The event ID to query
     * @return TicketNFT contract address (address(0) if event doesn't exist)
     */
    function getEventTicketNFT(uint256 _eventId) external view returns (address) {
        return events[_eventId].ticketNFT;
    }

    /**
     * @notice Returns the accumulated protocol fees available for withdrawal
     * @dev Helper function for frontend and monitoring
     * @return USDC balance available for protocol withdrawal (6 decimals)
     */
    function getProtocolBalance() external view returns (uint256) {
        return protocolBalance;
    }

}