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

// 定义Fixture函数
async function deployFixture() {
  // 定义用户
  const [owner, user1, user2] = await ethers.getSigners();
  // 给owner分配初始代币
  const initialSupply = ethers.parseEther("10000");
  
  // 通过代理部署NFT合约
  const MyNFTUpgradeable = await ethers.getContractFactory("MyNFTUpgradeable");
  const nft = await deployUUPSProxy(
    MyNFTUpgradeable,
    [],
    owner
  );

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
      // 查询NFT详情
      const nftDetails = await nft.getNFTDetails(tokenId);

      // 铸造需要支付代币,验证铸造前后余额变化
      await expect(mintTx).to.changeEtherBalances(ethers, [nft, user1], [price, -price])
      // 铸造会触发事件,验证事件及参数
      await expect(mintTx).to.emit(nft, "Mint").withArgs(user1.address, tokenId);
      // 验证所有者
      expect(owner).to.equal(user1.address);

      console.log(`  [NFT mint] before tokenId: ${beforeTokenId}`);
      console.log(`  [NFT mint] current tokenId: ${tokenId}`);
      console.log(`  [NFT mint] owner: ${owner}`);
      console.log(`  [NFT mint] NFT Details: ${nftDetails}`);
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
      const transferTx = await nft.connect(user1).safeTransferFrom(user1, user2, tokenId);
      // 查询转移后 owner
      const afterOwner = await nft.ownerOf(tokenId);

      // 转移会触发事件,验证事件及参数
      await expect(transferTx).to.emit(nft, "Transfer").withArgs(user1.address, user2.address, tokenId);
      // 验证转移后用户
      expect(afterOwner).to.equal(user2.address);

      console.log(`  [NFT transfer] before owner: ${beforeOwner}`);
      console.log(`  [NFT transfer] after owner: ${afterOwner}`);
    });
  });
});
