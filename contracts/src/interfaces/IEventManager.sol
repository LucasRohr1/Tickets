// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title IEventManager
 * @notice Interface for EventManager contract interactions
 * @dev Used by Marketplace to fetch event information for royalty distribution
 *      Follows Interface Segregation Principle - only exposes what external contracts need
 */
interface IEventManager {
    /**
     * @notice Returns the host address of a specific event
     * @dev Used by Marketplace to send 10% commission to the original event host
     * @param _eventId The event ID to query
     * @return Host address of the event (address(0) if event doesn't exist)
     */
    function getEventHost(uint256 _eventId) external view returns (address);
    
    /**
     * @notice Returns the TicketNFT contract address for a specific event
     * @dev Used by Marketplace for validation and NFT transfers
     * @param _eventId The event ID to query
     * @return Address of the TicketNFT contract for that event (address(0) if event doesn't exist)
     */
    function getEventTicketNFT(uint256 _eventId) external view returns (address);
}
