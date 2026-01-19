// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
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

    /// @notice Tracks seat availability: eventId => seatNumber => isAvailable
    mapping(uint256 => mapping(uint256 => bool)) public seatAvailability;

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
}