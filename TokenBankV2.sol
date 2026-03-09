// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "./IERC1363Receiver.sol";

/**
 * @title TokenBankV2
 * @dev 升级版 TokenBank，通过实现 IERC1363Receiver 接口支持 ERC1363 回调存款。
 *
 *      ┌─────────────────────────────────────────────────────────┐
 *      │             两种存款方式对比                               │
 *      ├──────────────────────┬──────────────────────────────────┤
 *      │  旧版 ERC20 存款      │  新版 ERC1363 回调存款             │
 *      ├──────────────────────┼──────────────────────────────────┤
 *      │  1. approve(bank, n) │  1. token.transferAndCall(       │
 *      │  2. bank.deposit(n)  │        bank, amount, ""         │
 *      │  （ 2笔交易 ）        │     )   （只需 1笔交易！）          │
 *      └──────────────────────┴──────────────────────────────────┘
 *
 *      安全机制：
 *      - 只接受指定 ERC1363Token 合约发来的回调（防止任意合约伪造回调）
 *      - 回调函数必须返回正确的 selector，否则转账回滚
 */
contract TokenBankV2 is IERC1363Receiver {
    using SafeERC20 for IERC20;

    // ──────────────────────────────────────────────────────────────────────────
    // 状态变量
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice 关联的 ERC1363 Token 合约地址
    IERC20 public immutable token;

    /// @notice 每个用户在本合约中的存款余额（单位：Token 最小单位）
    mapping(address => uint256) public balances;

    // ──────────────────────────────────────────────────────────────────────────
    // 事件
    // ──────────────────────────────────────────────────────────────────────────

    /// @dev 存款事件（无论通过哪种方式存款都触发）
    event Deposited(address indexed user, uint256 amount);

    /// @dev 提款事件
    event Withdrawn(address indexed user, uint256 amount);

    // ──────────────────────────────────────────────────────────────────────────
    // 构造函数
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * @param _tokenAddress 关联的 ERC1363Token 合约地址
     */
    constructor(address _tokenAddress) {
        require(_tokenAddress != address(0), "TokenBankV2: zero address");
        token = IERC20(_tokenAddress);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // 方式一：传统 ERC20 两步存款（保持向后兼容）
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * @notice 传统方式存入 Token（需要提前调用 token.approve(address(this), amount)）
     * @param amount 存入数量
     */
    function deposit(uint256 amount) external {
        require(amount > 0, "TokenBankV2: deposit amount must be > 0");

        // 将用户 Token 转移到本合约（需要提前 approve）
        token.safeTransferFrom(msg.sender, address(this), amount);

        balances[msg.sender] += amount;
        emit Deposited(msg.sender, amount);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // 方式二：ERC1363 回调存款（一步完成，用户体验更好）
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * @notice ERC1363 回调函数 —— 当用户调用 token.transferAndCall(address(this), amount) 时自动触发
     *
     * @dev 安全验证：
     *      1. `msg.sender` 必须是已知的 ERC1363Token 合约（防止任意合约伪造调用）
     *      2. `amount` 必须大于 0
     *      3. 必须返回正确的 selector，否则转账回滚
     *
     *      调用时序：
     *      用户 → token.transferAndCall(bank, amount, data)
     *           → token 内部先执行 transfer(bank, amount)
     *           → token 调用 bank.onTransferReceived(user, user, amount, data)  ← 此处
     *           ← bank 记录余额并返回 selector
     *           ← token 验证 selector 后完成整个流程
     *
     * @param  operator  调用 transferAndCall 的地址（通常等于 from）
     * @param  from      Token 原持有者（即实际的存款用户）
     * @param  amount    转账数量（Token 已转入本合约，此时可直接记账）
     * @param  data      附带数据（本合约暂不使用，可扩展用于指定子账户等逻辑）
     * @return bytes4    必须返回 `IERC1363Receiver.onTransferReceived.selector`
     */
    function onTransferReceived(
        address operator,
        address from,
        uint256 amount,
        bytes calldata data
    ) external override returns (bytes4) {
        // ✅ 安全检查：只接受来自指定 Token 合约的回调
        //    防止攻击者通过伪造合约调用此函数来刷余额
        require(
            msg.sender == address(token),
            "TokenBankV2: callback only from ERC1363 token"
        );

        // ✅ 数量检查
        require(amount > 0, "TokenBankV2: deposit amount must be > 0");

        // 此时 Token 已经由 ERC1363Token 合约完成了 transfer，已在本合约账户上
        // 直接为真实存款人（from）记账
        balances[from] += amount;

        emit Deposited(from, amount);

        // 消除未使用变量警告（operator 和 data 本合约不使用，但接口要求声明）
        (operator, data);

        // ✅ 返回正确 selector，告知 ERC1363Token 回调成功
        return IERC1363Receiver.onTransferReceived.selector;
    }

    // ──────────────────────────────────────────────────────────────────────────
    // 提款
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * @notice 提取自己的存款
     * @param amount 提取数量
     */
    function withdraw(uint256 amount) external {
        require(amount > 0, "TokenBankV2: withdraw amount must be > 0");
        require(
            balances[msg.sender] >= amount,
            "TokenBankV2: insufficient balance"
        );

        // 先扣余额（防止重入攻击）
        balances[msg.sender] -= amount;

        // 再转账
        token.safeTransfer(msg.sender, amount);

        emit Withdrawn(msg.sender, amount);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // 查询
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * @notice 查询本合约持有的 Token 总量
     * @return uint256 合约 Token 余额
     */
    function totalDeposited() external view returns (uint256) {
        return token.balanceOf(address(this));
    }
}
