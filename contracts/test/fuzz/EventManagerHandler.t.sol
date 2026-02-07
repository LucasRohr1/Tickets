// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {EventManager} from "../../src/EventManager.sol";
import {TicketNFT} from "../../src/TicketNFT.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title EventManagerHandler
 * @notice Handler for stateful fuzz testing of EventManager
 * @dev Defines valid operations that the fuzzer can call in random sequences
 *      Uses bound() to constrain inputs to valid ranges
 */
contract EventManagerHandler is Test {
    EventManager public eventManager;
    IERC20 public usdc;
    
    // Ghost variables to track state for invariants
    uint256 public ghost_totalTicketsSold;
    uint256 public ghost_totalRevenue;
    
    // Arrays to track actors and events
    address[] public actors;
    uint256[] public eventIds;
    
    // Mapping to track user purchases per event
    mapping(uint256 => mapping(address => uint256)) public ghost_userTickets;
    
    constructor(EventManager _eventManager, IERC20 _usdc) {
        eventManager = _eventManager;
        usdc = _usdc;
        
        // Initialize actors for testing
        actors.push(makeAddr("host1"));
        actors.push(makeAddr("host2"));
        actors.push(makeAddr("buyer1"));
        actors.push(makeAddr("buyer2"));
        actors.push(makeAddr("buyer3"));
    }
    
    // Modifier to select a random actor
    modifier useActor(uint256 actorSeed) {
        address actor = actors[bound(actorSeed, 0, actors.length - 1)];
        vm.startPrank(actor);
        _;
        vm.stopPrank();
    }
}
