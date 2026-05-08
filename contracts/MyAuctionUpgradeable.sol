// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "./modules/MyAuctionStorage.sol";
import "./handlers/datafeeds/DataFeedsHandler.sol";

/**
 * @title MyAuction可升级合约
 * @author xuliang
 */
contract MyAuctionUpgradeable is Initializable, OwnableUpgradeable, UUPSUpgradeable, ReentrancyGuard 
{
  using Counters for Counters.Counter;
  using MyAuctionStorage for MyAuctionStorage.MyAuction;

  // 安全计数器
  Counters.Counter private _auctionCounter;

  // 使用模块
  DataFeedsHandler public dataFeedsHandler;

  // 竞拍信息映射 - Auction ID => 竞拍信息
  mapping(uint256 => MyAuctionStorage.MyAuction) public auctions;
  // 待退款映射 - Auction ID => Highest Bidder => Highest Bid
  mapping(uint256 => mapping(address => uint256)) public pendingReturns;

  // 事件 - 出价
  event PlaceBid(address indexed bidder, uint256 indexed auctionId, uint256 amount);
  // 事件 - 提取出价退款
  event WithdrawBid(address indexed bidder, uint256 indexed auctionId, uint256 amount);

  // 构造器
  constructor() {
    _disableInitializers(); // 确保逻辑合约本身不会被初始化
  }

  /**
   * @dev 初始化函数
   * 
   * @param _dataFeedsAddress dataFeeds地址
   */
  function initialize(address _dataFeedsAddress) initializer public 
  {
    __Ownable_init();
    __UUPSUpgradeable_init();

    dataFeedsHandler = new DataFeedsHandler(_dataFeedsAddress); // 初始化数据源处理器地址
  }

  /**
   * @dev 升级合约的权限校验
   *
   * @param newImplementation 新版本合约地址
   */
  function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

  /**
   * @dev 创建竞拍
   *
   * @param nftContract NFT合约地址
   * @param tokenId NFT令牌ID
   * @param startPrice 起拍价格
   * @param durationHours 持续时长
   * @return newAuctionId 竞拍ID
   */
  function createAuction(
    address nftContract,
    uint256 tokenId,
    uint256 startPrice,
    uint256 durationHours       
  ) external 
  returns (uint256 newAuctionId) 
  {
    require(startPrice >= 10, unicode"起拍价格不能小于10美元");
    require(durationHours >= 1, unicode"拍卖有效时间不能小于1小时");
    require(nftContract != address(0), unicode"NFT合约地址不能为空");
    address owner = IERC721(nftContract).ownerOf(tokenId);
    require(msg.sender == owner, unicode"发起人并非NFT持有者");

    _auctionCounter.increment(); // 递增计数器
    newAuctionId = _auctionCounter.current(); // 获取当前计数器值

    // 创建新的竞拍
    auctions[newAuctionId] = MyAuctionStorage.createAuction(
      nftContract,
      tokenId,
      startPrice,
      durationHours
    );
  }

  /**
   * @dev 查询总竞拍数
   *
   * @return totalCount 总数
   */
  function totalAuctions() public view 
  returns (uint256 totalCount) 
  {
    totalCount = _auctionCounter.current();
  }

  /**
   * @dev 出价
   * 
   * @param auctionId 竞拍ID
   */
  function placeBid(uint256 auctionId) external payable {
    MyAuctionStorage.MyAuction storage auction = auctions[auctionId];
    require(auction.active, unicode"当前拍卖非活跃状态");
    require(block.timestamp < auction.endTime, unicode"当前拍卖已结束");
    require(msg.sender != auction.seller, unicode"卖家不可进行当前操作");
    uint256 placeBidUsd = dataFeedsHandler.parseEthToUsd(msg.value);
    require(placeBidUsd > auction.highestBid, unicode"出价不能低于当前最高价");

    // 如果有之前的最高出价者，退还他们的出价金额
    if (auction.highestBidder != address(0)) {
      pendingReturns[auctionId][auction.highestBidder] += auction.highestBid;
    }

    // 更新最高出价者和最高出价金额
    auction.highestBidder = msg.sender;
    auction.highestBid = placeBidUsd;

    // 触发出价事件
    emit PlaceBid(msg.sender, auctionId, msg.value);
  }

  /**
   * @dev 提取出价退款
   *
   * @param auctionId 竞拍ID
   */
  function withdrawBid(uint256 auctionId) external nonReentrant {
    uint256 usdAmount = pendingReturns[auctionId][msg.sender];
    require(usdAmount > 0, unicode"没有可退款金额");

    // 待退款金额清零
    pendingReturns[auctionId][msg.sender] = 0;

    // 计算待退款ETH金额
    uint256 ethAmount = dataFeedsHandler.parseUsdToEth(usdAmount);
    
    (bool success, ) = msg.sender.call{value: ethAmount}("");
    require(success, "Bidder withdrawal failed");

    // 触发提取出价退款事件
    emit WithdrawBid(msg.sender, auctionId, ethAmount);
  }

  /**
   * @dev 结束竞拍
   * 
   * @param auctionId 竞拍ID
   */
  function endAuction(uint256 auctionId) public nonReentrant {
    MyAuctionStorage.MyAuction storage auction = auctions[auctionId];
    require(auction.active, unicode"当前拍卖非活跃状态");
    require(block.timestamp >= auction.endTime, unicode"当前拍卖未结束");

    // 关闭竞拍
    auction.active = false;
    
    if (auction.highestBidder != address(0)) {
      // 转移NFT给最高出价者
      IERC721(auction.nftConstract).safeTransferFrom(
        auction.seller,
        auction.highestBidder,
        auction.tokenId
      );

      // 拍卖金额发送给卖家
      (bool successSeller, ) = auction.seller.call{value: dataFeedsHandler.parseUsdToEth(auction.highestBid)}("");
      require(successSeller, "Transfer to seller failed");
    } else {
      // 流拍
    }
  }

  /**
   * @dev 查询竞拍信息
   * 
   * @param auctionId 竞拍ID
   * @return auction 竞拍信息
   */
  function getAuctionDetails(uint256 auctionId) public view returns (MyAuctionStorage.MyAuction memory auction) {
    auction = auctions[auctionId];
  }

  modifier nonSeller(uint256 auctionId) {
    MyAuctionStorage.MyAuction storage auction = auctions[auctionId];
    require(msg.sender != auction.seller, unicode"卖家不可进行当前操作");  
    _;
  }
}