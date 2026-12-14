// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import "../src/Assignment.sol";

contract AssignmentTest is Test {
    MockCollateral token; MockPriceFeed feed; Stablecoin coin; DSCEngine e; address alice; address bob;
    function setUp() public {vm.warp(1000);token=new MockCollateral();feed=new MockPriceFeed(2000e8);coin=new Stablecoin();e=new DSCEngine(token,feed,coin,3600);coin.setEngine(address(e));alice=makeAddr("alice");bob=makeAddr("bob");token.transfer(alice,1 ether);vm.startPrank(alice);token.approve(address(e),1 ether);e.deposit(1 ether);e.mint(800 ether);vm.stopPrank();}
    function testPriceDropAndLiquidation() public {
        assertEq(e.healthFactor(alice),1.25 ether);
        vm.prank(alice);coin.transfer(bob,200 ether);vm.prank(bob);vm.expectRevert();e.liquidate(alice,200 ether);
        feed.setPrice(1400e8);uint256 before=e.healthFactor(alice);assertEq(before,0.875 ether);
        vm.prank(bob);e.liquidate(alice,200 ether);assertEq(e.debt(alice),600 ether);assertEq(coin.balanceOf(bob),0);assertGt(token.balanceOf(bob),0);assertGt(e.healthFactor(alice),before);
    }
    function testUnsafeMintAndRedeem() public {vm.startPrank(alice);vm.expectRevert();e.mint(201 ether);vm.expectRevert();e.redeem(0.3 ether);e.repay(800 ether);e.redeem(1 ether);vm.stopPrank();assertEq(e.debt(alice),0);assertEq(token.balanceOf(alice),1 ether);}
    function testStaleFeed() public {vm.warp(block.timestamp+3601);vm.expectRevert();e.healthFactor(alice);}
}
