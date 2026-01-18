// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";

/**
 * @title TicketNFT
 * @notice ERC721 NFT representing event tickets with controlled transfers
 * @dev Tickets are soul-bound by default, only transferable via authorized Marketplace
 */
contract TicketNFT is ERC721, Ownable {
    using Strings for uint256;

    // ============================================
    // STATE VARIABLES
    // ============================================

    /// @notice Address of the EventManager contract (can mint tickets)
    address public immutable EVENT_MANAGER;

    /// @notice Address of the Marketplace contract (can transfer tickets)
    address public marketplace;

    /// @notice ID of the event this NFT collection belongs to
    uint256 public immutable EVENT_ID;

    /// @notice Base URI for token metadata (IPFS)
    string private baseTokenURI;

    /// @notice Name of the event (for display purposes)
    string public eventName;

    /// @notice Total number of tickets minted for this event
    uint256 private _totalMinted;

    // ============================================
    // EVENTS
    // ============================================

    /// @notice Emitted when marketplace address is updated
    event MarketplaceUpdated(address indexed oldMarketplace, address indexed newMarketplace);

    /// @notice Emitted when base URI is updated
    event BaseURIUpdated(string newBaseURI);

    /// @notice Emitted when a ticket is burned
    event TicketBurned(uint256 indexed tokenId, address indexed owner);

    // ============================================
    // MODIFIERS
    // ============================================

    /**
     * @notice Restricts function access to only the EventManager contract
     * @dev Used to control minting permissions
     */
    modifier onlyEventManager() {
        require(msg.sender == EVENT_MANAGER, "Only EventManager can call this");
        _;
    }

    /**
     * @notice Validates that a token exists before proceeding
     * @dev Checks if the token has a valid owner (not address(0))
     * @param tokenId The token ID to validate
     */
    modifier tokenIsNotZeroAddress(uint256 tokenId) {
        require(_ownerOf(tokenId) != address(0), "Token is not zero address");
        _;
    }


    // ============================================
    // CONSTRUCTOR
    // ============================================

    /**
     * @notice Creates a new TicketNFT collection for an event
     * @param _name Name of the NFT collection (e.g., "Rock Concert Tickets")
     * @param _symbol Symbol for the collection (e.g., "ROCK01")
     * @param _eventManager Address of the EventManager contract
     * @param _marketplace Address of the Marketplace contract
     * @param _eventId ID of the event
     * @param _baseUri Base URI for IPFS metadata
     * @param _eventName Name of the event
     */
    constructor(
        string memory _name,
        string memory _symbol,
        address _eventManager,
        address _marketplace,
        uint256 _eventId,
        string memory _baseUri,
        string memory _eventName
    ) ERC721(_name, _symbol) Ownable(msg.sender) {
        require(_eventManager != address(0), "Invalid EventManager address");
        require(_marketplace != address(0), "Invalid Marketplace address");
        require(bytes(_baseUri).length > 0, "Base URI cannot be empty");

        EVENT_MANAGER = _eventManager;
        marketplace = _marketplace;
        EVENT_ID = _eventId;
        baseTokenURI = _baseUri;
        eventName = _eventName;
    }

    // ============================================
    // CORE FUNCTIONS
    // ============================================

    /**
     * @notice Mints a new ticket NFT to a buyer
     * @dev Only EventManager can call this function when a user purchases a ticket
     * @param to Address receiving the ticket (the buyer)
     * @param tokenId Seat number (e.g., seat 42 = tokenId 42)
     */
    function mint(address to, uint256 tokenId) external onlyEventManager {
        _safeMint(to, tokenId);
        _totalMinted++;
    }

    /**
     * @dev Internal function to check if caller is the Marketplace
     * @dev Reverts if caller is not the Marketplace contract
     */
    function _checkMarketplace() internal view {
        require(msg.sender == marketplace, "Tickets are soul-bound: only transferable via Marketplace");
    }

    /**
     * @notice Returns the metadata URI for a ticket NFT
     * @dev Overrides ERC721.tokenURI() to return IPFS link
     * @param tokenId The ticket ID to get metadata URI for
     * @return Full IPFS URI (e.g., "ipfs://QmXyz.../42.json")
     */
    function tokenURI(uint256 tokenId)
        public
        view
        override
        tokenIsNotZeroAddress(tokenId)
        returns (string memory)
    {
        return string(abi.encodePacked(baseTokenURI, tokenId.toString(), ".json"));
    }

    // ============================================
    // ADMIN FUNCTIONS
    // ============================================

    /**
     * @notice Updates the marketplace address
     * @dev Only owner can call. Needed if marketplace contract is upgraded
     * @param _newMarketplace New marketplace contract address
     */
    function updateMarketplace(address _newMarketplace) external onlyOwner 
    {
        require(_newMarketplace != address(0), "Invalid marketplace address");
        address oldMarketplace = marketplace;
        marketplace = _newMarketplace;
        emit MarketplaceUpdated(oldMarketplace, _newMarketplace);
    }

    /**
     * @notice Updates the base URI for token metadata
     * @dev Only owner can call. Useful if migrating IPFS hosting or updating metadata
     * @param _newBaseURI New IPFS base URI (e.g., "ipfs://QmNewCID/")
     */
    function setBaseURI(string memory _newBaseURI) external onlyOwner 
    {
        require(bytes(_newBaseURI).length > 0, "Base URI cannot be empty");
        baseTokenURI = _newBaseURI;
        emit BaseURIUpdated(_newBaseURI);
    }

    /**
     * @notice Returns the current base URI for metadata
     * @dev Helper function for frontend and debugging
     * @return The base URI string
     */
    function getBaseURI() external view returns (string memory) {
        return baseTokenURI;
    }

    // ============================================
    // TICKET LIFECYCLE
    // ============================================

    /**
     * @notice Burns a ticket NFT (typically after event is over)
     * @dev Only the owner of the ticket can burn it
     * @param tokenId The ticket ID to burn
     */
    function burn(uint256 tokenId) external {
        require(ownerOf(tokenId) == msg.sender, "Only ticket owner can burn");
        _burn(tokenId);
        emit TicketBurned(tokenId, msg.sender);
    }

    /**
     * @notice Returns the total number of tickets minted for this event
     * @dev Useful for analytics and tracking ticket sales
     * @return Total number of tickets minted
     */
    function totalSupply() external view returns (uint256) {
        return _totalMinted;
    }

    // ============================================
    // TRANSFER CONTROL (SOUL-BOUND)
    // ============================================

    /**
     * @notice Hook that prevents free transfers of tickets (soul-bound mechanism)
     * @dev Tickets can only be transferred by the Marketplace contract for controlled resales
     *      This prevents scalpers from freely moving tickets outside our platform
     *      Uses OpenZeppelin v5 _update hook (replaces _beforeTokenTransfer)
     * @param to Address receiving the ticket (address(0) for burning)
     * @param tokenId The ticket being transferred
     * @param auth Address authorized to perform the transfer
     * @return from Address that previously owned the token
     */
    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal virtual override returns (address) {
        address from = _ownerOf(tokenId);

        // Allow minting: when ticket is first created (from == address(0))
        if (from == address(0)) {
            return super._update(to, tokenId, auth);
        }

        // Allow burning: when ticket is destroyed (to == address(0))
        if (to == address(0)) {
            return super._update(to, tokenId, auth);
        }

        // For all other transfers: ONLY Marketplace can move tickets
        // This ensures all resales go through our platform and pay the 10% commission
        _checkMarketplace();

        return super._update(to, tokenId, auth);
    }
}
