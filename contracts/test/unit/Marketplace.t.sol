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

// ============================================
// TEST CONTRACT
// ============================================

contract MarketplaceTest is Test {
    Marketplace public implementation;
    Marketplace public marketplace;
    ERC1967Proxy public proxy;
    
    MockERC20 public usdc;
    MockEventManager public eventManager;
    
    address public owner = address(1);
    address public user1 = address(2);
    
    function setUp() public {
        // Deploy mock contracts
        usdc = new MockERC20();
        eventManager = new MockEventManager();
        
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
}