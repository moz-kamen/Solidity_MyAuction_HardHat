// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "./modules/MyNFTStorage.sol";
import "./libraries/RarityLibrary.sol";

import "hardhat/console.sol";

/**
 * @title MyNFT可升级合约
 * @author xuliang
 */
contract MyNFTUpgradeable is Initializable, ERC721Upgradeable, OwnableUpgradeable, UUPSUpgradeable
{
  using Counters for Counters.Counter;
  using MyNFTStorage for MyNFTStorage.MyNFT;
  using RarityLibrary for RarityLibrary.Rarity;

  // // 最大供应量
  // uint256 public constant MAX_SUPPLY = 10000;
  // // 铸造价格
  // uint256 public constant MINT_PRICE = 0.01 ether;

  // 安全计数器
  Counters.Counter internal _tokenIdCounter;

  // tokenId => MyNFT 信息映射
  mapping(uint256 => MyNFTStorage.MyNFT) public nfts;

  // 事件 - 铸造
  event Mint(address indexed minter, uint256 indexed tokenId);

  // 构造器
  constructor() {
    _disableInitializers(); // 确保逻辑合约本身不会被初始化
  }

  /**
   * @dev 初始化函数
   */
  function initialize() initializer public 
  {
    __ERC721_init("MyNFT", "MKMT");
    __Ownable_init();
    __UUPSUpgradeable_init();
  }

  /**
   * @dev 升级合约的权限校验
   *
   * @param newImplementation 新版本合约地址
   */
  function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

  /** ==================== 合约功能方法 ==================== */

  /**
   * @dev 铸造MyNFT
   *
   * @return newTokenId 令牌ID
   */
  function mint() external payable virtual
  returns (uint256 newTokenId) 
  {
    // 检查供应量限制
    // require(_tokenIdCounter.current() < MAX_SUPPLY, "Max supply reached");
    require(_tokenIdCounter.current() < 10000, unicode"当前NFT铸造数量已超限额");
    // 检查支付金额
    // require(msg.value >= MINT_PRICE, "Insufficient payment");
    require(msg.value >= (0.01 ether), unicode"支付金额不足以铸造当前NFT");

    // 计数器生成令牌ID
    _tokenIdCounter.increment();
    newTokenId = _tokenIdCounter.current();

    // 安全铸造
    _safeMint(msg.sender, newTokenId);

    // 生成MyNFT并存储
    MyNFTStorage.MyNFT memory nft = MyNFTStorage.createNFT();
    nfts[newTokenId] = nft;

    // 触发铸造事件
    emit Mint(msg.sender, newTokenId);
  }

  /**
   * @dev 查询总供应量
   *
   * @return totalCount 总数
   */
  function totalSupply() external view 
  returns (uint256 totalCount) 
  {
    totalCount = _tokenIdCounter.current();
  }

  /**
   * @dev 获取NFT详情
   * 
   * @param tokenId 令牌ID
   * @return nft MyNFT
   */
  function getNFTDetails(uint256 tokenId) public view
  returns (MyNFTStorage.MyNFT memory nft) 
  {
    nft = nfts[tokenId];
  }
}