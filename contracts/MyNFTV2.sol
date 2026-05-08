// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "./MyNFTUpgradeable.sol";
import "./handlers/ivrf/VRFHandler.sol";
import "./handlers/ivrf/interfaces/IVRFCallback.sol";
// import "./libraries/RarityLibrary.sol";

/**
 * @title MyNFT V2版本合约
 * @author xuliang
 */
contract MyNFTV2 is IVRFCallback, MyNFTUpgradeable
{
  using Counters for Counters.Counter;
  using MyNFTStorage for MyNFTStorage.MyNFT;
  // using Rarity for RarityLibrary.Rarity;

  // 使用模块
  VRFHandler public vrfHandler;

  // 事件 - 揭示
  event Reveal(string indexed rarityName, uint256 indexed tokenId);

  /**
   * @dev 初始化函数V2
   *
   * @param _vrfCoordinator VRF地址
   * @param _keyHash 令牌HASH
   * @param _subscriptionId 订阅ID
   */
  function initializeV2(address _vrfCoordinator, bytes32 _keyHash, uint256 _subscriptionId) reinitializer(2) public {
    vrfHandler = new VRFHandler(_vrfCoordinator, _keyHash, _subscriptionId); // 创建VRF处理器实例
  }

  /** ==================== 合约功能方法 ==================== */

  /**
   * @dev 铸造MyNFT
   *
   * @return newTokenId 令牌ID
   */
  function mint() external payable override
  returns (uint256 newTokenId) 
  {
    // 检查供应量限制
    // require(_tokenIdCounter.current() < MAX_SUPPLY, unicode"当前NFT铸造数量已超限额");
    // 检查支付金额
    // require(msg.value >= MINT_PRICE, unicode"支付金额不足以铸造当前NFT");

    // 计数器生成令牌ID
    _tokenIdCounter.increment();
    newTokenId = _tokenIdCounter.current();

    // 安全铸造
    _safeMint(msg.sender, newTokenId);

    // 请求随机数
    uint256 requestId = vrfHandler.requestRandomWords(
      _tokenIdCounter.current(), address(this)
    );

    // 生成MyNFT并存储
    MyNFTStorage.MyNFT memory nft = MyNFTStorage.createNFT(requestId);
    nfts[newTokenId] = nft;

    // // 触发铸造事件
    // emit Mint(msg.sender, newTokenId);
  }

  /**
   * @dev VRF回调函数
   *
   * @param tokenId 令牌ID
   * @param randomNumber 随机数
   */
  function handleVRFCallback(uint256 tokenId, uint256 randomNumber) external override
  {
    // 根据随机数计算稀有度
    // string memory rarityName = RarityLibrary.getRarityName(RarityLibrary.assignRarity(randomNumber));
    string memory rarityName;
    if (randomNumber == 1000) {
      rarityName = "epic";
    } else {
      rarityName = "common";
    }

    // 更新NFT信息 - 设置稀有度和揭示时间，标记为已揭示
    MyNFTStorage.MyNFT storage nft = nfts[tokenId];
    nft.rarity = randomNumber;
    nft.rarityName = rarityName;
    nft.revealTime = block.timestamp;
    nft.revealed = true;

    // 触发揭示事件
    emit Reveal(rarityName, tokenId);
  }
}