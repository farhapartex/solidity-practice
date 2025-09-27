// SPDX-License-Identifier: MIT 

pragma solidity ^0.8.19;

contract OwnershipTransfer {
    
    address private owner;
    address private pendingOwner;
    address[] public ownershipHistory;

    mapping(address => bool) public authorizedOperators;

    // Events
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event OwnershipTransferInitiated(address indexed currentOwner, address indexed pendingOwner);
    event OperatorAuthorized(address indexed operator);
    event OperatorRevoked(address indexed operator);
    event EmergencyAction(string action, address indexed executor);
    event ContractPaused(address indexed by);
    event ContractUnpaused(address indexed by);

    bool public paused = false;

    modifier onlyOwner(){
        require(msg.sender == owner, "Caller is not the owner");
        _;
    }

    modifier onlyPendingOwner(){
        require(msg.sender == pendingOwner, "Caller is not the pending owner");
        _;
    }

    modifier onlyAuthorized(){
        require(msg.sender == owner || authorizedOperators[msg.sender], "Caller is not authorized");
        _;
    }

    modifier whenNotPaused(){
        require(!paused, "Contract is paused");
        _;
    }

    modifier whenPaused(){
        require(paused, "Contract is not paused");
        _;
    }

    constructor(){
        owner = msg.sender;
        ownershipHistory.push(msg.sender);
        emit OwnershipTransferred(address(0), msg.sender);
    }

    function getOwner() public view returns(address){
        return owner;
    }

    function transferOwnership(address newOwner) public onlyOwner{
        require(newOwner != address(0), "New owner can not be zero address");
        require(newOwner != owner, "New owner is the same as current owner");

        pendingOwner = newOwner;
        emit OwnershipTransferInitiated(owner, newOwner);
    }

    function acceptOwnership() public onlyPendingOwner {
        address previousOwner = owner;
        owner = pendingOwner;
        pendingOwner = address(0);
        ownershipHistory.push(owner);
        emit OwnershipTransferred(previousOwner, owner);
    }

    function cancelOwnership() public onlyOwner {
        require(pendingOwner != address(0), "No pending ownership transfer");
        pendingOwner = address(0);
    }

    function forceTransferOwnership(address newOwner) public onlyOwner {
        require(newOwner != address(0), "New owner cannot be zero address");
        address previousOwner = owner;
        owner = newOwner;
        pendingOwner = address(0);
        ownershipHistory.push(owner);
        emit OwnershipTransferred(previousOwner, owner);
    }

    function renonceOwnership() public onlyOwner {
        address previousOwner = owner;
        owner = address(0);
        pendingOwner = address(0);
        emit OwnershipTransferred(previousOwner, address(0));
    }


    function authorizeOperator(address operator) public onlyOwner {
        require(operator != address(0), "Operator address cannot be zero address");
        require(!authorizedOperators[operator], "Operator already authorized");

        authorizedOperators[operator] = true;
        emit OperatorAuthorized(operator);
    }

    function revokeOperator(address operator) public onlyOwner {
        require(authorizedOperators[operator], "Operator not authorized");
        authorizedOperators[operator] = false;
        emit OperatorRevoked(operator);
    }

    function pause() public onlyOwner whenNotPaused {
        paused = true;
        emit ContractPaused(msg.sender);
    }

    function unpause() public onlyOwner whenPaused{
        paused = false;
        emit ContractUnpaused(msg.sender);
    }

    function ownerOnlyAction() public view onlyOwner returns (string memory) {
        return "This action was executed by the owner";
    }

    function authorizedAction() public view onlyAuthorized returns (string memory) {
        return "This action was executed by an authorized user";
    }

    receive() external payable {
        require(!paused, "Contract is paused");
     }
}