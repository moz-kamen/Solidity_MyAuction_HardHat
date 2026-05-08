// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@chainlink/contracts/src/v0.8/shared/mocks/MockV3Aggregator.sol";

contract DataFeedsMock is MockV3Aggregator {
  constructor(
    int256 _initialAnswer
  ) MockV3Aggregator(8, _initialAnswer) {}
}