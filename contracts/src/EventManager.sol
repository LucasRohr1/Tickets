// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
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
 */
contract EventManager is Initializable, UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuard {
    using SafeERC20 for IERC20;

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
     */
    function initialize(
        address _usdc,
        address _marketplace,
        string memory _baseTokenURI
    ) external initializer {
        // Input validation
        require(_usdc != address(0), "Invalid USDC address");
        require(_marketplace != address(0), "Invalid Marketplace address");
        require(bytes(_baseTokenURI).length > 0, "Base URI cannot be empty");

        // Initialize inherited contracts
        __Ownable_init(msg.sender);

        // Set state variables
        USDC = IERC20(_usdc);
        marketplace = _marketplace;
        baseTokenURI = _baseTokenURI;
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
     * @dev Transfers USDC from buyer and mints TicketNFT(s). Uses nonReentrant to prevent reentrancy attacks
     * @param _eventId ID of the event to buy tickets for
     * @param _seatNumbers Array of seat numbers to purchase (e.g., [1, 5, 42])
     */
    function buyTickets(
        uint256 _eventId,
        uint256[] calldata _seatNumbers
    ) external nonReentrant {
        // ========================================
        // VALIDATIONS (Checks)
        // ========================================
        
        // Load event into memory (gas optimization)
        Event storage eventData = events[_eventId];
        
        // Validate event exists and is active
        require(eventData.host != address(0), "Event does not exist");
        require(eventData.isActive, "Event is not active");
        
        // Validate at least one seat is being purchased
        require(_seatNumbers.length > 0, "Must purchase at least one ticket");
        
        // Validate user doesn't exceed max tickets per user
        uint256 currentUserTickets = userTicketCount[_eventId][msg.sender];
        require(
            currentUserTickets + _seatNumbers.length <= eventData.maxTicketsPerUser,
            "Exceeds max tickets per user"
        );
        
        // Validate all seats are valid and available
        for (uint256 i = 0; i < _seatNumbers.length; i++) {
            uint256 seatNumber = _seatNumbers[i];
            
            // Check seat number is within capacity
            require(seatNumber > 0 && seatNumber <= eventData.capacity, "Invalid seat number");
            
            // Check seat is not already occupied
            require(!seatOccupied[_eventId][seatNumber], "Seat already sold");
            
            // Check for duplicate seats in the same purchase
            for (uint256 j = i + 1; j < _seatNumbers.length; j++) {
                require(_seatNumbers[i] != _seatNumbers[j], "Duplicate seat numbers");
            }
        }
        
        // Calculate total price
        uint256 totalPrice = eventData.ticketPrice * _seatNumbers.length;
        
        // ========================================
        // STATE CHANGES (Effects)
        // ========================================
        
        // Mark seats as occupied and mint NFTs
        for (uint256 i = 0; i < _seatNumbers.length; i++) {
            uint256 seatNumber = _seatNumbers[i];
            
            // Mark seat as occupied
            seatOccupied[_eventId][seatNumber] = true;
            
            // Mint ticket NFT to buyer (tokenId = seat number)
            ITicketNFT(eventData.ticketNFT).mint(msg.sender, seatNumber);
        }
        
        // Update counters
        eventData.ticketsSold += _seatNumbers.length;
        userTicketCount[_eventId][msg.sender] += _seatNumbers.length;
        
        // Credit host's withdrawable balance
        hostBalance[eventData.host] += totalPrice;
        
        // ========================================
        // EXTERNAL INTERACTIONS (Interactions)
        // ========================================
        
        // Transfer USDC from buyer to contract
        USDC.safeTransferFrom(msg.sender, address(this), totalPrice);
        
        // Emit purchase event
        emit TicketsPurchased(
            _eventId,
            msg.sender,
            _seatNumbers,
            totalPrice
        );
    }
}