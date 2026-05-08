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

  // 4、部署代理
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
  const [owner, user1, user2] = await ethers.getSigners();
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

  return { nft, owner, user1, user2, initialSupply };
}

describe("MyNFT", function () {
  // 部署
  describe("MyNFT Deploy", function () {
    it("部署", async function () {
      const { nft } = await networkHelpers.loadFixture(deployFixture);
    });
  });

  // 测试
  describe("MyNFT Test", function () {
    it("铸造NTF - 检查铸造前后数据变化", async function () {
      const { nft, user1 } = await networkHelpers.loadFixture(deployFixture);

      let price = ethers.parseEther("0.01");

      // 查询铸造前 tokenId
      const beforeTokenId = await nft.totalSupply();
      // 执行铸造
      const mintTx = await nft.connect(user1).mint({value: price});
      // 查询当前 tokenId
      const tokenId = await nft.totalSupply();
      // 查询owner
      const owner = await nft.ownerOf(tokenId);

      // 查询回调前NFT详情
      const beforeNFTDetails = await nft.getNFTDetails(tokenId);
      // 触发VRF回调
      const vrfCallbackTx = await nft.handleVRFCallback(tokenId, 1000);
      // 查询回调后NFT详情
      const afterNFTDetails = await nft.getNFTDetails(tokenId);

      // 铸造需要支付代币,验证铸造前后余额变化
      await expect(mintTx).to.changeEtherBalances(ethers, [nft, user1], [price, -price])
      // 铸造会触发事件,验证事件及参数
      // await expect(mintTx).to.emit(nft, "Mint").withArgs(user1.address, tokenId);
      // 验证所有者
      expect(owner).to.equal(user1.address);
      // 验证揭示后NFT稀有度
      expect(afterNFTDetails.rarityName).to.equal("epic");
      // VRF回调触发事件,验证事件及参数
      await expect(vrfCallbackTx).to.emit(nft, "Reveal").withArgs("epic", tokenId);

      console.log(`  [NFT mint] before tokenId: ${beforeTokenId}`);
      console.log(`  [NFT mint] current tokenId: ${tokenId}`);
      console.log(`  [NFT mint] owner: ${owner}`);
      console.log(`  [NFT mint] before NFT Details: ${beforeNFTDetails}`);
      console.log(`  [NFT mint] after NFT Details: ${afterNFTDetails}`);
    });

    it("转移NTF - 检查转移前后数据变化", async function () {
      const { nft, user1, user2 } = await networkHelpers.loadFixture(deployFixture);

      let price = ethers.parseEther("0.01");

      // 执行铸造
      await nft.connect(user1).mint({value: price});
      // 查询 tokenId
      const tokenId = await nft.totalSupply();
      console.log(`  [NFT transfer] tokenId: ${tokenId}`);
      // 查询转移前 owner
      const beforeOwner = await nft.ownerOf(tokenId);
      // 执行转移
      await nft.connect(user1).safeTransferFrom(user1, user2, tokenId);
      // 查询转移后 owner
      const afterOwner = await nft.ownerOf(tokenId);

      console.log(`  [NFT transfer] before owner: ${beforeOwner}`);
      console.log(`  [NFT transfer] after owner: ${afterOwner}`);
    });
  });
});
