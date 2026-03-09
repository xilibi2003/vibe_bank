// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./IBank.sol";

contract Admin {
    address public owner;

    event OwnershipTransferred(address indexed oldOwner, address indexed newOwner);
    event AdminWithdrawn(address indexed bank, uint256 amount);

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    receive() external payable {}

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Invalid owner");
        address oldOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }

    function adminWithdraw(IBank bank) external onlyOwner {
        uint256 amount = address(bank).balance;
        require(amount > 0, "No funds in bank");
        bank.withdraw(amount, payable(address(this)));
        emit AdminWithdrawn(address(bank), amount);
    }
}
