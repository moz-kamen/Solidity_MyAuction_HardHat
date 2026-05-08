// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "../libraries/RarityLibrary.sol";

/**
 * @title MyNFT存储工具类
 * @author xuliang
 */
library MyNFTStorage {
  struct MyNFT {
    uint256 vrfRequestId;         // VRF请求ID
    uint256 purchaseTime;         // 购买时间
    uint256 revealTime;           // 揭示时间
    uint256 rarity;               // 稀有度
    string rarityName;            // 稀有度名称
    bool revealed;                // 是否已揭示
  }

  /**
   * @dev 生成MyNFT(V1版本实时随机生成稀有度)
   *
   * @return nft MyNFT
   */
  function createNFT() internal view
  returns (MyNFT memory nft) 
  {
    // 随机生成稀有度
    uint256 rarity = getRandomNumber();
    string memory rarityName = RarityLibrary.getRarityName(RarityLibrary.assignRarity(rarity));

    nft = MyNFT({
      vrfRequestId: 0,                // 设置空的VRF请求ID
      purchaseTime: block.timestamp,  // 记录购买时间
      revealTime: block.timestamp,    // 初始揭示时间为0
      rarity: rarity,                 // 稀有度
      rarityName: rarityName,         // 稀有度名称
      revealed: true                  // 初始状态为未揭示
    });
  }
 
  /**
   * @dev 生成MyNFT(V2版本延时揭示稀有度)
   *
   * @param _requestId VRF请求ID
   * @return nft MyNFT
   */
  function createNFT(uint256 _requestId) internal view
  returns (MyNFT memory nft) 
  {
    nft = MyNFT({
      vrfRequestId: _requestId,             // 设置VRF请求ID
      purchaseTime: block.timestamp,        // 记录购买时间
      revealTime: 0,                        // 初始揭示时间为0
      rarity: 0,                            // 初始稀有度为未揭示
      rarityName: "unknown",                // 初始稀有度名称
      revealed: false                       // 初始状态为未揭示
    });
    return nft;
  }

  /**
   * @dev 生成 1 到 10000 之间的随机数
   */
  function getRandomNumber() private view 
  returns (uint256) {
    return uint256(keccak256(abi.encodePacked(
      block.prevrandao, // 随机性源 (PoS 机制下的伪随机)
      block.timestamp,   // 区块时间戳
      msg.sender,        // 调用者地址
      uint256(0)
    )));
  }
}