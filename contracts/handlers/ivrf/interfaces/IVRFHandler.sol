// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

/**
 * @title VRF适配器接口
 * @author xuliang
 */
interface IVRFHandler {

  /**
   * @dev 请求随机数
   *
   * @param tokenId 令牌ID
   * @param callbackContract 合约地址
   * @return requestId 
   */
  function requestRandomWords(uint256 tokenId, address callbackContract) external returns (uint256 requestId);

  /**
   * @dev 处理VRF回调
   *
   * @param requestId 请求ID
   * @param randomWords 随机数数组 
   */
  function fulfillRandomWords(uint256 requestId, uint256[] memory randomWords) external;
}