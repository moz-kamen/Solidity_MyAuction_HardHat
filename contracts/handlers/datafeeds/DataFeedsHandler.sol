// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import "hardhat/console.sol";

/**
 * @title DataFeeds适配器
 * @author xuliang
 */
contract DataFeedsHandler {
  AggregatorV3Interface internal dataFeed;

  /**
   * @dev 构造器
   * @param _dataFeedsAddress dataFeeds地址
   */
  constructor(address _dataFeedsAddress) {
      dataFeed = AggregatorV3Interface(_dataFeedsAddress);
  }

  /**
   * @dev 价格转换 ETH -> USD
   *
   * @param ethAmount ETH金额
   * @return usdAmount USD金额
   */
  function parseEthToUsd(uint256 ethAmount) external view returns (uint256 usdAmount) {
    // 获取 USD / ETH 汇率
    (, int256 price, , , ) = dataFeed.latestRoundData();
    // 计算
    usdAmount = ethAmount * uint256(price) / 1e8;
  }

  /**
   * @dev 价格转换 USD -> ETH
   *
   * @param usdAmount USD金额
   * @return ethAmount ETH金额
   */
  function parseUsdToEth(uint256 usdAmount) external view returns (uint256 ethAmount) {
    // 获取 USD / ETH 汇率
    (, int256 price, , , ) = dataFeed.latestRoundData();
    // 计算
    ethAmount = usdAmount * 1e8 / uint256(price);
  }
}