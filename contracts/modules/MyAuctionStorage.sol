// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

/**
 * @title MyAuction存储工具类
 * @author xuliang
 */
library MyAuctionStorage {
  struct MyAuction {
    address nftConstract;   // NFT合约地址
    address seller;         // 卖家地址
    uint256 tokenId;        // Token ID
    uint256 startPrice;     // 起拍价(美元)

    uint256 highestBid;     // 最高出价金额(美元)
    address highestBidder;  // 最高出价者地址
    uint256 endTime;        // 拍卖结束时间

    bool active;            // 竞拍是否激活
  }
 
  /**
   * @dev 生成MyAuction
   *
   * @param nftContract NFT合约地址
   * @param tokenId NFT令牌ID
   * @param startPrice 起拍价格
   * @param durationHours 持续时长
   * @return auction MyAuction
   */
  function createAuction(
    address nftContract,
    uint256 tokenId,
    uint256 startPrice,
    uint256 durationHours  
  ) internal view
  returns (MyAuction memory auction) 
  {
    auction = MyAuction({
      nftConstract: nftContract,                            // NFT合约地址
      seller: msg.sender,                                   // 所有者
      tokenId: tokenId,                                     // NFT令牌ID
      startPrice: startPrice,                               // 起拍价格
      highestBid: startPrice,                               // 当前竞拍价格
      highestBidder: address(0),                            // 当前竞拍人
      endTime: block.timestamp + durationHours * 1 hours,   // 竞拍结束时间
      active: true
    });
  }
}