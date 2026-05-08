import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

/**
 * NFT部署模块（仅部署实现合约）
 */
export default buildModule("MyAuctionModule", (m) => {
  // 部署实现合约
  const implementation = m.contract("MyAuctionUpgradeable", [], {
    id: "MyAuctionImplementation",
  });

  // 返回部署结果
  return { implementation };
});