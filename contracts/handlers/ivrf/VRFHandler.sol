// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@chainlink/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";
import "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import "./interfaces/IVRFHandler.sol";
import "./interfaces/IVRFCallback.sol";

/**
 * @title VRF适配器
 * @author xuliang
 */
contract VRFHandler is VRFConsumerBaseV2Plus {

  // Chainlink VRF相关变量
  bytes32 private keyHash;
  uint256 private subscriptionId;
  uint16 private requestConfirmations = 3;
  uint32 private callbackGasLimit = 100000;
  uint32 private numWords = 1;

  // RequestId => TokenId 映射
  mapping(uint256 => uint256) private requestIdToTokenId;

  // RequestId => Callback Contract 映射
  mapping(uint256 => address) private requestIdToCallbackContract;

  /**
   * @dev 构造函数
   *
   * @param _vrfCoordinator VRF地址
   * @param _keyHash 令牌HASH
   * @param _subscriptionId 订阅ID
   */
  constructor(address _vrfCoordinator, bytes32 _keyHash, uint256 _subscriptionId) VRFConsumerBaseV2Plus(_vrfCoordinator) {
    keyHash = _keyHash;
    subscriptionId = _subscriptionId;
  }

  /**
   * @dev 请求随机数
   *
   * @param tokenId 令牌ID
   * @param callbackContract 合约地址
   * @return requestId 
   */
  function requestRandomWords(uint256 tokenId, address callbackContract) external
  returns (uint256 requestId) 
  {
    // 使用 VRFV2PlusClient 构建请求
    VRFV2PlusClient.RandomWordsRequest memory request = VRFV2PlusClient.RandomWordsRequest({
      keyHash: keyHash,
      subId: subscriptionId,
      requestConfirmations: requestConfirmations,
      callbackGasLimit: callbackGasLimit,
      numWords: numWords,
      extraArgs: VRFV2PlusClient._argsToBytes(
        VRFV2PlusClient.ExtraArgsV1({
          nativePayment: false // 是否使用原生代币支付，默认为 false (使用 LINK)
        })
      )
    });

    // 发送请求
    requestId = s_vrfCoordinator.requestRandomWords(request); // 发送请求并获取请求ID

    // 存储requestId与tokenId和回调合约地址的映射
    requestIdToTokenId[requestId] = tokenId;
    requestIdToCallbackContract[requestId] = callbackContract;

    return requestId;
  }

  /**
   * @dev 处理VRF回调
   * @param requestId 请求ID
   * @param randomWords 随机数数组 
   */
  function fulfillRandomWords(uint256 requestId, uint256[] calldata randomWords) internal override 
  {
    // 获取请求ID和回调合约地址
    uint256 tokenId = requestIdToTokenId[requestId];
    address callbackContract = requestIdToCallbackContract[requestId];

    if (tokenId != 0 && callbackContract != address(0)) {
      // 调用回调合约的接口 - 传递请求ID和随机数
      IVRFCallback(callbackContract).handleVRFCallback(tokenId, randomWords[0]);

      // 清理映射
      delete requestIdToTokenId[requestId];
      delete requestIdToCallbackContract[requestId];
    }
  }
}