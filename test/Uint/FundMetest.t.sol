// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {FundMe} from "../../src/FundMe.sol";
import {Test} from "forge-std/Test.sol";
import {DeployFundMe} from "../../script/DeployFundMe.s.sol";

contract FundMetest is Test {
    FundMe fundme;
    address USER = makeAddr("user");
    uint256 constant SEND_VALUE = 0.1 ether;
    uint256 constant STARTING_BALANCE = 10 ether;

    function setUp() external {
        //    fundme = new FundMe(0x694AA1769357215DE4FAC081bf1f309aDC325306);
        DeployFundMe delopFundMe = new DeployFundMe();
        fundme = delopFundMe.run();
        vm.deal(USER, STARTING_BALANCE);
    }

    function testminimumDollarIsFive() public view {
        assertEq(fundme.MINIMUM_USD(), 5e18); //assertEq 是 Foundry 测试框架给测试合约用的“断言相等”工具函数，
    }

    function testOwerIsSender() public view {
        assertEq(fundme.getOwner(), msg.sender);
    }

    function testPriceFeedVersionIsAccurate() public view {
        uint256 version = fundme.getVersion();
        assertEq(version, 4);
    }

    function testFundFailsWIthoutEnoughETH() public {
        vm.expectRevert(); // <- The next line after this one should revert! If not test fails.
        fundme.fund(); // <- We send 0 value
    }

    function testFundUpdatesFundDataStructure() public {
        //验证 fund() 后，合约内部记录的用户捐款金额是否正确更新。
        vm.prank(USER);
        fundme.fund{value: SEND_VALUE}();
        uint256 amountFunded = fundme.getAddressToAmountFunded(USER);
        assertEq(amountFunded, SEND_VALUE);
    }

    modifier funded() {
        //在需要「已筹集资金」的测试中直接加上 funded 修饰符，就能自动模拟合约中已有资金。
        vm.prank(USER);
        fundme.fund{value: SEND_VALUE}();
        assert(address(fundme).balance > 0);
        _;
    }

    function testOnlyOwnerCanWithdraw() public {
        vm.prank(USER); //验证非 owner 调用 withdraw() 会失败。
        fundme.fund{value: SEND_VALUE}();
        vm.expectRevert();
        vm.prank(USER);
        fundme.withdraw();
    }

    function testAddsFunderToArrayOfFunders() public {
        //验证调用 fund() 后，用户地址是否被正确加入到 funders 数组中。
        vm.startPrank(USER);
        fundme.fund{value: SEND_VALUE}();
        vm.stopPrank();
        address funder = fundme.getFunder(0);
        assertEq(funder, USER);
    }

    function testWithdrawFromASingleFunder() public funded {
        //测试 owner 能成功提取合约中资金，且金额转移正确。
        //核心逻辑：
        //在提款前后，检查余额的变化。
        //提款后合约余额应为 0。
        //owner 的余额应增加等于提款金额。
        uint256 startingFundMeBalance = address(fundme).balance;
        uint256 startingOwnerBalance = fundme.getOwner().balance;
        vm.startPrank(fundme.getOwner());
        fundme.withdraw();
        uint256 endingFundMeBalance = address(fundme).balance;
        uint256 endingOwnerBalance = fundme.getOwner().balance;
        assertEq(endingFundMeBalance, 0);
        assertEq(
            startingFundMeBalance + startingOwnerBalance,
            endingOwnerBalance
        );
    }

    function testWithdrawFromMultipleFunders() public funded {
        uint160 numberOfFunders = 10; //验证当有多个用户捐款时，withdraw() 依然能正确提取所有资金。
        uint160 startingFunderIndex = 1;
        for (
            uint160 i = startingFunderIndex;
            i < numberOfFunders + startingFunderIndex;
            i++
        ) {
            // we get hoax from stdcheats
            // prank + deal
            hoax(address(i), SEND_VALUE);
            //hoax() 一次性创建多个伪造账户，每个账户都有余额并执行捐款。
            //检查：
            //合约余额清空；
            //owner 收到所有资金；
            //收到的总额正确（(numberOfFunders + 1) * SEND_VALUE）。
            fundme.fund{value: SEND_VALUE}();
        }
        uint256 startingFundMeBalance = address(fundme).balance;
        uint256 startingOwnerBalance = fundme.getOwner().balance;

        vm.startPrank(fundme.getOwner());
        fundme.withdraw();
        vm.stopPrank();

        assert(address(fundme).balance == 0);
        assert(
            startingFundMeBalance + startingOwnerBalance ==
                fundme.getOwner().balance
        );
        assert(
            (numberOfFunders + 1) * SEND_VALUE ==
                fundme.getOwner().balance - startingOwnerBalance
        );
    }
}
