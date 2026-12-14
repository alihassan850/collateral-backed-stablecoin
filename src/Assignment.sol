// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
interface IPriceFeed {
    function decimals() external view returns(uint8);
    function latestRoundData() external view returns(uint80,int256,uint256,uint256,uint80);
}
contract MockCollateral is ERC20 {
    constructor() ERC20("Mock Wrapped Ether","mWETH"){_mint(msg.sender,1000 ether);}
}
contract MockPriceFeed is IPriceFeed {
    int256 private price; uint256 private updated; uint80 private round;
    constructor(int256 p){setPrice(p);}
    function decimals() external pure returns(uint8){return 8;}
    function setPrice(int256 p) public {price=p;updated=block.timestamp;round++;}
    function latestRoundData() external view returns(uint80,int256,uint256,uint256,uint80){return(round,price,updated,updated,round);}
}
contract Stablecoin is ERC20,Ownable {
    address public engine;
    constructor() ERC20("Demo USD","dUSD") Ownable(msg.sender){}
    function setEngine(address e) external onlyOwner {require(engine==address(0)&&e.code.length>0,"engine already set or invalid");engine=e;}
    modifier onlyEngine(){require(msg.sender==engine,"only engine");_;}
    function mint(address to,uint256 amount) external onlyEngine {_mint(to,amount);}
    function burn(address from,uint256 amount) external onlyEngine {_burn(from,amount);}
}
abstract contract EngineCore {
    using SafeERC20 for IERC20;
    IERC20 public collateralToken;
    IPriceFeed public priceFeed;
    Stablecoin public stablecoin;
    uint256 public maxPriceAge;
    mapping(address=>uint256) public collateral;
    mapping(address=>uint256) public debt;
    uint256 private locked;
    uint256 public constant PRECISION=1e18;
    uint256 public constant LIQ_THRESHOLD=50; // 50% of collateral value backs debt
    uint256 public constant LIQ_BONUS=10;
    event Deposited(address indexed user,uint256 amount);
    event Minted(address indexed user,uint256 amount,uint256 fee);
    event Repaid(address indexed user,uint256 amount);
    event Redeemed(address indexed user,uint256 amount);
    event Liquidated(address indexed borrower,address indexed liquidator,uint256 repaid,uint256 seized);
    modifier nonReentrant(){require(locked==0,"reentrant");locked=1;_;locked=0;}
    function _init(IERC20 token,IPriceFeed feed,Stablecoin coin,uint256 age) internal {
        require(address(collateralToken)==address(0)&&address(token).code.length>0&&address(feed).code.length>0&&address(coin).code.length>0&&age>0,"bad init");
        collateralToken=token;priceFeed=feed;stablecoin=coin;maxPriceAge=age;
    }
    function price18() public view returns(uint256){
        (uint80 round,int256 answer,,uint256 updated,uint80 answered)=priceFeed.latestRoundData();
        require(answer>0&&updated>0&&updated<=block.timestamp&&block.timestamp-updated<=maxPriceAge&&answered>=round,"invalid price");
        uint8 decimals=priceFeed.decimals();require(decimals<=18,"unsupported feed decimals");
        return uint256(answer)*10**(18-decimals);
    }
    function collateralUSD(uint256 amount) public view returns(uint256){return Math.mulDiv(amount,price18(),PRECISION);}
    function healthFactor(address user) public view returns(uint256){uint256 d=debt[user];if(d==0)return type(uint256).max;return Math.mulDiv(Math.mulDiv(collateralUSD(collateral[user]),LIQ_THRESHOLD,100),PRECISION,d);}
    function deposit(uint256 amount) external nonReentrant {
        require(amount>0,"zero deposit");uint256 beforeBalance=collateralToken.balanceOf(address(this));collateralToken.safeTransferFrom(msg.sender,address(this),amount);
        require(collateralToken.balanceOf(address(this))-beforeBalance==amount,"unsupported collateral");collateral[msg.sender]+=amount;emit Deposited(msg.sender,amount);
    }
    function mintFee() public view virtual returns(uint256){return 0;}
    function feeRecipient() public view virtual returns(address){return address(0);}
    function mint(uint256 amount) external nonReentrant {
        uint256 fee=mintFee();require(amount>fee,"amount must exceed fee");debt[msg.sender]+=amount;require(healthFactor(msg.sender)>=PRECISION,"undercollateralized");
        stablecoin.mint(msg.sender,amount-fee);if(fee>0)stablecoin.mint(feeRecipient(),fee);emit Minted(msg.sender,amount,fee);
    }
    function repay(uint256 amount) external nonReentrant {require(amount>0&&amount<=debt[msg.sender],"invalid repayment");debt[msg.sender]-=amount;stablecoin.burn(msg.sender,amount);emit Repaid(msg.sender,amount);}
    function redeem(uint256 amount) external nonReentrant {
        require(amount>0&&amount<=collateral[msg.sender],"invalid redemption");collateral[msg.sender]-=amount;require(healthFactor(msg.sender)>=PRECISION,"unsafe redemption");collateralToken.safeTransfer(msg.sender,amount);emit Redeemed(msg.sender,amount);
    }
    function liquidate(address borrower,uint256 amount) external nonReentrant {
        require(msg.sender!=borrower,"self liquidation");uint256 beforeHealth=healthFactor(borrower);require(beforeHealth<PRECISION,"healthy");
        require(amount>0&&amount<=debt[borrower],"invalid debt amount");uint256 seize=Math.mulDiv(Math.mulDiv(amount,100+LIQ_BONUS,100),PRECISION,price18());
        require(seize>0&&seize<=collateral[borrower],"insufficient collateral");debt[borrower]-=amount;collateral[borrower]-=seize;
        require(healthFactor(borrower)>beforeHealth,"health not improved");stablecoin.burn(msg.sender,amount);collateralToken.safeTransfer(msg.sender,seize);emit Liquidated(borrower,msg.sender,amount,seize);
    }
}

contract DSCEngine is EngineCore {
    constructor(IERC20 t,IPriceFeed f,Stablecoin c,uint256 age){_init(t,f,c,age);}
}
