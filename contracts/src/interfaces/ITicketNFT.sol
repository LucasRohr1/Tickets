// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title ITicketNFT
 * @notice Interface for TicketNFT contract interactions
 * @dev Used by EventManager and Marketplace to interact with ticket NFTs
 */
interface ITicketNFT {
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
    function EVENT_ID() external view returns (uint256);

    /**
     * @notice Returns the total supply of tickets minted
     * @return Total tickets minted
     */
    function totalSupply() external view returns (uint256);
}