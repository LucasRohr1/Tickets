// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title ITicketNFT
 * @notice Interface for TicketNFT contract interactions
 * @dev Used by EventManager and Marketplace to interact with ticket NFTs
 *      Extends ERC721 standard functions needed for marketplace operations
 */
interface ITicketNFT {
     // ============================================
    // INITIALIZATION (for Minimal Proxy Pattern)
    // ============================================
    
    /**
     * @notice Initializes a cloned TicketNFT contract
     * @dev Can only be called once per clone (initializer modifier)
     * @param _name Name of the NFT collection
     * @param _symbol Symbol of the NFT collection
     * @param _eventManager Address of the EventManager contract
     * @param _marketplace Address of the Marketplace contract
     * @param _eventId ID of the event this NFT belongs to
     * @param _baseTokenURI Base URI for token metadata
     * @param _eventName Name of the event
     */
    function initialize(
        string memory _name,
        string memory _symbol,
        address _eventManager,
        address _marketplace,
        uint256 _eventId,
        string memory _baseTokenURI,
        string memory _eventName
    ) external;
    
    /**
     * @notice Mints a new ticket NFT
     * @param to Address receiving the ticket
     * @param tokenId Seat number (token ID)
     */
    function mint(address to, uint256 tokenId) external;

    /**
     * @notice Returns the event ID this NFT collection belongs to
     * @return Event ID
     */
    function eventId() external view returns (uint256);

    /**
     * @notice Returns the total supply of tickets minted
     * @return Total tickets minted
     */
    function totalSupply() external view returns (uint256);

    // ============================================
    // ERC721 STANDARD FUNCTIONS (for Marketplace)
    // ============================================
    
    /**
     * @notice Returns the owner of a specific token
     * @param tokenId The token ID to query
     * @return Address of the token owner
     */
    function ownerOf(uint256 tokenId) external view returns (address);
    
    /**
     * @notice Returns the approved address for a specific token
     * @param tokenId The token ID to query
     * @return Address approved to transfer the token
     */
    function getApproved(uint256 tokenId) external view returns (address);
    
    /**
     * @notice Checks if an operator is approved for all tokens of an owner
     * @param owner Address of the token owner
     * @param operator Address to check approval for
     * @return True if operator is approved for all owner's tokens
     */
    function isApprovedForAll(address owner, address operator) external view returns (bool);
    
    /**
     * @notice Transfers a token from one address to another
     * @dev Only Marketplace can call this due to soul-bound mechanism
     * @param from Current owner of the token
     * @param to Address to transfer the token to
     * @param tokenId Token ID to transfer
     */
    function transferFrom(address from, address to, uint256 tokenId) external;
}