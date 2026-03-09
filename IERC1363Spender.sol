// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IERC1363Spender
 * @dev Interface for any contract that wants to support `approveAndCall`
 *      from ERC1363 token contracts.
 *
 *      实现此接口的合约可以在被授权（approve）时收到回调通知，
 *      从而可以在同一笔交易中完成"授权 + 操作"，无需用户分两步操作。
 */
interface IERC1363Spender {
    /**
     * @notice Handle the approval of ERC1363 tokens.
     * @dev 当通过 `approveAndCall` 被授权时，此函数会被调用。
     *      若要接受授权，必须返回此函数的 selector（即 `bytes4(keccak256("onApprovalReceived(address,uint256,bytes)"))`）。
     *      若返回其他值或抛出异常，授权操作将会回滚。
     *
     * @param owner     授权 Token 的持有者地址
     * @param amount    被授权的 Token 数量
     * @param data      附带的额外调用数据（可为空）
     * @return bytes4   必须返回 `IERC1363Spender.onApprovalReceived.selector`
     */
    function onApprovalReceived(
        address owner,
        uint256 amount,
        bytes calldata data
    ) external returns (bytes4);
}
