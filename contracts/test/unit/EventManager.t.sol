// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {EventManager} from "../../src/EventManager.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

// Mock V2 for upgrade testing
contract EventManagerV2 is EventManager {
    // Add a new function to verify upgrade worked
    function version() external pure returns (uint256) {
        return 2;
    }
}

contract EventManagerTest is Test {
    EventManager public eventManager;
    EventManager public implementation;
    
    // Mock addresses
    address public mockUSDC;
    address public mockMarketplace;
    string public baseTokenURI = "ipfs://QmTest/";
    
    // Test actors
    address public owner = makeAddr("owner");

    function setUp() public {
        // Deploy mock contracts
        mockUSDC = makeAddr("mockUSDC");
        mockMarketplace = makeAddr("mockMarketplace");
        
        // Deploy implementation
        implementation = new EventManager();
        
        // Encode initialize call
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            baseTokenURI
        );
        
        // Deploy proxy and initialize (from owner)
        vm.prank(owner);
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        eventManager = EventManager(address(proxy));
    }

    // ============================================
    // CONSTRUCTOR TESTS
    // ============================================
    
    function test_Constructor_DisablesInitializers() public {
        // The implementation contract should not be initializable
        vm.expectRevert();
        implementation.initialize(mockUSDC, mockMarketplace, baseTokenURI);
    }

    // ============================================
    // INITIALIZE TESTS - Success Case
    // ============================================
    
    function test_Initialize_Success() public view {
        // Verify all state variables are set correctly
        assertEq(address(eventManager.USDC()), mockUSDC, "USDC address incorrect");
        assertEq(eventManager.marketplace(), mockMarketplace, "Marketplace address incorrect");
        assertEq(eventManager.baseTokenURI(), baseTokenURI, "Base URI incorrect");
        assertEq(eventManager.nextEventId(), 1, "nextEventId should start at 1");
        assertEq(eventManager.owner(), owner, "Owner should be the initializer");
    }

    // ============================================
    // INITIALIZE TESTS - Invalid Parameters
    // ============================================
    
    function test_Initialize_RevertsIf_USDCIsZeroAddress() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            address(0),  // Invalid USDC address
            mockMarketplace,
            baseTokenURI
        );
        
        vm.expectRevert("Invalid USDC address");
        new ERC1967Proxy(address(newImplementation), initData);
    }
    
    function test_Initialize_RevertsIf_MarketplaceIsZeroAddress() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            address(0),  // Invalid marketplace address
            baseTokenURI
        );
        
        vm.expectRevert("Invalid Marketplace address");
        new ERC1967Proxy(address(newImplementation), initData);
    }
    
    function test_Initialize_RevertsIf_BaseURIIsEmpty() public {
        EventManager newImplementation = new EventManager();
        
        bytes memory initData = abi.encodeWithSelector(
            EventManager.initialize.selector,
            mockUSDC,
            mockMarketplace,
            ""  // Empty base URI
        );
        
        vm.expectRevert("Base URI cannot be empty");
        new ERC1967Proxy(address(newImplementation), initData);
    }

    // ============================================
    // INITIALIZE TESTS - Reentrancy Protection
    // ============================================
    
    function test_Initialize_CannotBeCalledTwice() public {
        // Try to initialize the already initialized proxy
        vm.expectRevert();
        eventManager.initialize(mockUSDC, mockMarketplace, baseTokenURI);
    }

    // ============================================
    // UPGRADE TESTS - Authorization
    // ============================================
    
    function test_AuthorizeUpgrade_OnlyOwnerCanUpgrade() public {
        // Deploy new implementation
        EventManager newImplementation = new EventManager();
        
        // Owner can upgrade
        vm.prank(owner);
        eventManager.upgradeToAndCall(address(newImplementation), "");
        
        // Verify upgrade succeeded by checking implementation address
        // Note: This tests that no revert occurred
    }
    
    function test_AuthorizeUpgrade_RevertsIf_NonOwnerTriesToUpgrade() public {
        // Deploy new implementation
        EventManager newImplementation = new EventManager();
        
        address nonOwner = makeAddr("nonOwner");
        
        // Non-owner cannot upgrade
        vm.prank(nonOwner);
        vm.expectRevert();
        eventManager.upgradeToAndCall(address(newImplementation), "");
    }
    
    // ============================================
    // UPGRADE TESTS - Storage Preservation
    // ============================================
    
    function test_Upgrade_PreservesStorageState() public {
        // Deploy V2 implementation
        EventManagerV2 newImplementation = new EventManagerV2();
        
        // Store state before upgrade
        address usdcBefore = address(eventManager.USDC());
        address marketplaceBefore = eventManager.marketplace();
        string memory baseURIBefore = eventManager.baseTokenURI();
        uint256 nextEventIdBefore = eventManager.nextEventId();
        address ownerBefore = eventManager.owner();
        
        // Perform upgrade
        vm.prank(owner);
        eventManager.upgradeToAndCall(address(newImplementation), "");
        
        // Cast to V2 to access new functions
        EventManagerV2 eventManagerV2 = EventManagerV2(address(eventManager));
        
        // Verify storage is preserved
        assertEq(address(eventManagerV2.USDC()), usdcBefore, "USDC changed");
        assertEq(eventManagerV2.marketplace(), marketplaceBefore, "Marketplace changed");
        assertEq(eventManagerV2.baseTokenURI(), baseURIBefore, "Base URI changed");
        assertEq(eventManagerV2.nextEventId(), nextEventIdBefore, "NextEventId changed");
        assertEq(eventManagerV2.owner(), ownerBefore, "Owner changed");
        
        // Verify new functionality works
        assertEq(eventManagerV2.version(), 2, "Version should be 2");
    }
}