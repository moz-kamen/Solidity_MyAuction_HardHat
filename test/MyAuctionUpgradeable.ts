import { expect } from "chai";
import { network } from "hardhat";

// 连接网络
const { ethers, networkHelpers } = await network.create();

async function deployUUPSProxy(
  ContractFactory: any, 
  initArgs: any[],
  signer: any
) {
  // 1. 部署逻辑合约 (Implementation)
  const implementation = await ContractFactory.connect(signer).deploy();
  await implementation.waitForDeployment();
  const implementationAddress = await implementation.getAddress();

  // 2. 准备初始化数据 (Encode initialize function call)
  const initData = ContractFactory.interface.encodeFunctionData("initialize", initArgs);

  // 3. 创建 ERC1967Proxy 代理合约工厂并部署
  const ProxyFactory = await ethers.getContractFactory("ERC1967ProxyMock");

  // 部署代理：传入逻辑地址和初始化数据
  const proxy = await ProxyFactory.deploy(implementationAddress, initData);
  await proxy.waitForDeployment();
  const proxyAddress = await proxy.getAddress();

  // 5. 返回代理合约实例
  return await ethers.getContractAt(ContractFactory.interface, proxyAddress);
}

async function upgradeUUPSProxy(
  proxyAddress: string,
  NewImplementationFactory: any,
  initArgs: any[],
  signer: any
) {
  // 1. 部署新的实现合约
  const newImplementation = await NewImplementationFactory.connect(signer).deploy();
  await newImplementation.waitForDeployment();
  const newImplementationAddress = await newImplementation.getAddress();

  // 2. 获取代理合约实例（使用新实现的接口）
  const proxy = await ethers.getContractAt(NewImplementationFactory.interface, proxyAddress);

  // 3. 准备初始化数据 (Encode initialize function call)
  const initData = NewImplementationFactory.interface.encodeFunctionData("initializeV2", initArgs);

  // 4. 调用 upgradeToAndCall 函数（UUPS 模式）
  const upgradeTx = await proxy.connect(signer).upgradeToAndCall(
    newImplementationAddress,
    initData
  );
  await upgradeTx.wait();

  // 5. 返回升级后的代理合约实例
  return await ethers.getContractAt(NewImplementationFactory.interface, proxyAddress);
}

// 定义Fixture函数
async function deployFixture() {
  // 定义用户
  const [owner, user1, user2, user3] = await ethers.getSigners();
  // 给owner分配初始代币
  const initialSupply = ethers.parseEther("10000");

  // 部属VRFMock合约
  const vrfMock = await ethers.deployContract("VRFMock", [0, 20000000000, "1000000000000000000"]);
  await vrfMock.waitForDeployment();

  // VRF address
  const vrfCoordinator = await vrfMock.getAddress();
  // VRF keyHash
  const keyHash = "0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae";
  // VRF subscriptionId
  const tx = await vrfMock.createSubscription();
  const receipt = await tx.wait();
  const event = vrfMock.interface.parseLog(receipt!.logs[0]);
  const subscriptionId = event!.args.subId;
  // VRF subscriptionId 充值
  await vrfMock.fundSubscription(subscriptionId, ethers.parseEther("100"));

  // 通过代理部署NFT合约
  const MyNFTUpgradeable = await ethers.getContractFactory("MyNFTUpgradeable");
  const nftProxy = await deployUUPSProxy(
    MyNFTUpgradeable,
    [],
    owner
  );
  // 通过代理部属升级后的合约
  const MyNFTV2 = await ethers.getContractFactory("MyNFTV2");
  const nft = await upgradeUUPSProxy(
    await nftProxy.getAddress(),
    MyNFTV2,
    [vrfCoordinator, keyHash, subscriptionId],
    owner
  );

  // 订阅VRF
  await vrfMock.addConsumer(subscriptionId, nft.vrfHandler());

  // 部属DataFeedsMock合约
  const ethToUsdPrice = 2000
  const dataFeedsMock = await ethers.deployContract("DataFeedsMock", [ethToUsdPrice]);
  await dataFeedsMock.waitForDeployment();

  // 通过代理部署Auction合约
  const MyAuctionUpgradeable = await ethers.getContractFactory("MyAuctionUpgradeable");
  const auction = await deployUUPSProxy(
    MyAuctionUpgradeable,
    [await dataFeedsMock.getAddress()],
    owner
  );

  return { nft, auction, owner, user1, user2, user3, initialSupply, ethToUsdPrice };
}

describe("MyAuction", function () {
  // 部署
  describe("MyAuction Deploy", function () {
    it("部署", async function () {
      const { nft, auction } = await networkHelpers.loadFixture(deployFixture);
    });
  });

  // 测试
  describe("MyAuction Test", function () {
    it("创建竞拍 - 检查竞拍信息", async function () {
      const { nft, auction, user1, ethToUsdPrice } = await networkHelpers.loadFixture(deployFixture);

      let priceUSD = 10;
      let price = priceUSD * 1e8 / ethToUsdPrice;

      // 执行铸造
      await nft.connect(user1).mint({value: price});
      // 查询 tokenId
      const tokenId = await nft.totalSupply();

      // 执行创建竞拍
      await auction.connect(user1).createAuction(nft.target, tokenId, priceUSD, 1);
      // 查询 auctionId
      const auctionId = await auction.totalAuctions();

      // 查询竞拍信息
      const auctionInfo = await auction.getAuctionDetails(auctionId);

      // 检查竞拍信息
      expect(auctionInfo.nftConstract).to.equal(nft.target);
      expect(auctionInfo.seller).to.equal(user1.address);
      expect(auctionInfo.tokenId).to.equal(tokenId);
      expect(auctionInfo.startPrice).to.equal(priceUSD);
      expect(auctionInfo.highestBid).to.equal(priceUSD);
      expect(auctionInfo.highestBidder).to.equal(ethers.ZeroAddress);
      expect(auctionInfo.active).to.equal(true);

      console.log(`  [Auction create] tokenId: ${tokenId}`);
      console.log(`  [Auction create] auctionId: ${auctionId}`);
      console.log(`  [Auction create] auctionInfo: ${auctionInfo}`);
    });

    it("出价 - 检查出价前后数据变化", async function () {
      const { nft, auction, user1, user2, ethToUsdPrice } = await networkHelpers.loadFixture(deployFixture);

      let priceUSD = 10;
      let price = priceUSD * 1e8 / ethToUsdPrice;

      // 执行铸造
      await nft.connect(user1).mint({value: price});
      // 查询 tokenId
      const tokenId = await nft.totalSupply();

      // 执行创建竞拍
      await auction.connect(user1).createAuction(nft.target, tokenId, priceUSD, 1);
      // 查询 auctionId
      const auctionId = await auction.totalAuctions();

      // 出价
      let bidAmountUSD = 15;
      let bidAmount = bidAmountUSD * 1e8 / ethToUsdPrice;
      const placeBidTx = await auction.connect(user2).placeBid(auctionId, {value: bidAmount});

      // 查询竞拍信息
      const auctionInfo = await auction.getAuctionDetails(auctionId);

      // 出价需要支付代币,验证出价前后余额变化
      await expect(placeBidTx).to.changeEtherBalances(ethers, [auction, user2], [bidAmount, -bidAmount]);
      // 出价会触发事件,验证事件及参数
      await expect(placeBidTx).to.emit(auction, "PlaceBid").withArgs(user2.address, tokenId, bidAmount);
      // 检查竞拍信息
      expect(auctionInfo.highestBidder).to.equal(user2.address);
      expect(auctionInfo.highestBid).to.equal(bidAmountUSD);

      console.log(`  [Auction placeBid] tokenId: ${tokenId}`);
      console.log(`  [Auction placeBid] auctionId: ${auctionId}`);
      console.log(`  [Auction placeBid] auctionInfo: ${auctionInfo}`);
    });

    it("提取出价退款 - 检查前后数据变化", async function () {
      const { nft, auction, user1, user2, user3, ethToUsdPrice } = await networkHelpers.loadFixture(deployFixture);

      let priceUSD = 10;
      let price = priceUSD * 1e8 / ethToUsdPrice;

      // 执行铸造
      await nft.connect(user1).mint({value: price});
      // 查询 tokenId
      const tokenId = await nft.totalSupply();

      // 执行创建竞拍
      await auction.connect(user1).createAuction(nft.target, tokenId, priceUSD, 1);
      // 查询 auctionId
      const auctionId = await auction.totalAuctions();

      // 用户2出价
      let bidAmount2USD = 15;
      let bidAmount2 = bidAmount2USD * 1e8 / ethToUsdPrice;
      await auction.connect(user2).placeBid(auctionId, {value: bidAmount2});

      // 用户3出价
      let bidAmount3USD = 20;
      let bidAmount3 = bidAmount3USD * 1e8 / ethToUsdPrice;
      await auction.connect(user3).placeBid(auctionId, {value: bidAmount3});

      // 用户2退款
      const withdrawBidTx = await auction.connect(user2).withdrawBid(auctionId);

      // 查询竞拍信息
      const auctionInfo = await auction.getAuctionDetails(auctionId);

      // 验证提现前后余额变化
      await expect(withdrawBidTx).to.changeEtherBalances(ethers, [auction, user2], [-bidAmount2, bidAmount2]);
      // 提现会触发事件,验证事件及参数
      await expect(withdrawBidTx).to.emit(auction, "WithdrawBid").withArgs(user2.address, tokenId, bidAmount2);
      // 检查竞拍信息
      expect(auctionInfo.highestBidder).to.equal(user3.address);
      expect(auctionInfo.highestBid).to.equal(bidAmount3USD);

      console.log(`  [Auction bid] tokenId: ${tokenId}`);
      console.log(`  [Auction bid] auctionId: ${auctionId}`);
      console.log(`  [Auction bid] auctionInfo: ${auctionInfo}`);
    });

    it("结束竞拍 - 检查前后数据变化", async function () {
      const { nft, auction, user1, user2, ethToUsdPrice } = await networkHelpers.loadFixture(deployFixture);

      let priceUSD = 10;
      let price = priceUSD * 1e8 / ethToUsdPrice;

      // 执行铸造
      await nft.connect(user1).mint({value: price});
      // 查询 tokenId
      const tokenId = await nft.totalSupply();

      // 执行创建竞拍
      await auction.connect(user1).createAuction(nft.target, tokenId, priceUSD, 1);
      // 查询 auctionId
      const auctionId = await auction.totalAuctions();

      // 出价
      let bidAmountUSD = 15;
      let bidAmount = bidAmountUSD * 1e8 / ethToUsdPrice;
      await auction.connect(user2).placeBid(auctionId, {value: bidAmount});

      // 授权合约Auction操作NFT
      await nft.connect(user1).setApprovalForAll(auction.target, true);

      // 时间推进一小时
      await networkHelpers.time.increase(3600);

      // 结束竞拍
      await expect(
        auction.connect(user1).endAuction(auctionId)
      ).to.changeEtherBalances(
        ethers, [auction, user1], [-bidAmount, bidAmount]
      );

      // 检查竞拍信息
      const auctionInfo = await auction.getAuctionDetails(auctionId);
      expect(auctionInfo.active).to.equal(false);

      // 查询结束竞拍后 owner
      const afterOwner = await nft.ownerOf(tokenId);
      expect(afterOwner).to.equal(user2.address);

      console.log(`  [Auction end] tokenId: ${tokenId}`);
      console.log(`  [Auction end] auctionId: ${auctionId}`);
      console.log(`  [Auction end] auctionInfo: ${auctionInfo}`);
    });
  });
});
