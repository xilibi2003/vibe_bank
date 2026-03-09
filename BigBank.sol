// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./Bank.sol";

contract BigBank is Bank {
    uint256 public constant MIN_DEPOSIT = 0.001 ether;

    event AdminTransferred(address indexed oldAdmin, address indexed newAdmin);

    modifier minDeposit() {
        require(msg.value > MIN_DEPOSIT, "Deposit must be > 0.001 ether");
        _;
    }

    function deposit() external payable override minDeposit {
        _deposit(msg.sender, msg.value);
    }

    receive() external payable override minDeposit {
        _deposit(msg.sender, msg.value);
    }

    fallback() external payable override minDeposit {
        _deposit(msg.sender, msg.value);
    }

    function transferAdmin(address newAdmin) external onlyAdmin {
        require(newAdmin != address(0), "Invalid admin");
        address oldAdmin = admin;
        admin = newAdmin;
        emit AdminTransferred(oldAdmin, newAdmin);
    }
}
