// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import "../src/Assignment.sol";
contract Deploy is Script {
    function run() external {
        vm.startBroadcast();
        IERC20 token; IPriceFeed feed;
        if(vm.envOr("LOCAL_MODE",true)){token=new MockCollateral();feed=new MockPriceFeed(2000e8);}
        else {token=IERC20(vm.envAddress("COLLATERAL_TOKEN"));feed=IPriceFeed(vm.envAddress("PRICE_FEED"));}
        Stablecoin coin=new Stablecoin();
        DSCEngine e=new DSCEngine(token,feed,coin,vm.envOr("MAX_PRICE_AGE",uint256(3600))); coin.setEngine(address(e));
        console2.log("Collateral",address(token));console2.log("Price feed",address(feed));console2.log("Stablecoin",address(coin));console2.log("Engine",address(e));
        vm.stopBroadcast();
    }
}
