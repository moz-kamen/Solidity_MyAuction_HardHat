// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

/**
 * @title 稀有度工具库
 * @author xuliang
 */
library RarityLibrary {
  // ============ 常量 ============
  uint256 public constant COMMON_PROBABILITY = 6000;      // 60%
  uint256 public constant RARE_PROBABILITY = 2500;        // 25%
  uint256 public constant EPIC_PROBABILITY = 1200;        // 12%
  uint256 public constant LEGENDARY_PROBABILITY = 300;    // 3%

  // ============ 枚举 ============
  enum Rarity {
    Unknown,     // 未揭示
    Common,      // 普通 60%
    Rare,        // 稀有 25%
    Epic,        // 史诗 12%
    Legendary    // 传说 3%
  }

  /**
   * @dev 根据随机数分配稀有度
   *
   * @param randomness 随机数
   * @return rarity 稀有度枚举
   */
  function assignRarity(uint256 randomness) internal pure
  returns (Rarity rarity)
  {
    uint256 randomValue = randomness % 10000;

    if (randomValue < LEGENDARY_PROBABILITY) {
      return Rarity.Legendary;
    } else if (
      randomValue < LEGENDARY_PROBABILITY + EPIC_PROBABILITY
    ) {
      return Rarity.Epic;
    } else if (
      randomValue < LEGENDARY_PROBABILITY + EPIC_PROBABILITY + RARE_PROBABILITY
    ) {
      return Rarity.Rare;
    } else {
      return Rarity.Common;
    }
  }

  /**
   * @dev 将稀有度转换为字符串
   *
   * @param rarity 稀有度枚举
   * @return rarityName 稀有度字符串
   */
  function getRarityName(Rarity rarity) internal pure
  returns (string memory rarityName)
  {
      if (rarity == Rarity.Common) rarityName = "common";
      else if (rarity == Rarity.Rare) rarityName = "rare";
      else if (rarity == Rarity.Epic) rarityName = "epic";
      else if (rarity == Rarity.Legendary) rarityName = "legendary";
      else rarityName = "unknown";
  }
}