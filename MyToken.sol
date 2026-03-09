// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// 如果你在本地运行（如 Hardhat 或 Foundry），请确保安装了 @openzeppelin/contracts
// 如果你使用的是 Remix，它会自动从 GitHub 下载该依赖。
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MyToken is ERC20 {
    constructor() ERC20("MyToken", "MTK") {
        // 发行 10000 个 Token 给合约部署者
        // ERC20 默认包含 18 位小数，因此实际数量为 10000 * 10^18
        _mint(msg.sender, 10000 * 10 ** decimals());
    }
}
