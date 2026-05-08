// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

/**
 * @title VRF回调接口
 * @author xuliang
 */
interface IVRFCallback {

  /**
   * @dev 处理VRF回调
   *
   * @param tokenId 令牌ID
   * @param randomness 随机数
   */
  function handleVRFCallback(uint256 tokenId, uint256 randomness) external;
}