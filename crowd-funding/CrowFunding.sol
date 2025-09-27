// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

contract CrowdFundingPlatform {
    struct Campaign {
        address payable creator;
        string title;
        string description;
        uint goalAmount;
        uint deadline;
        uint amountRaised;
        bool goalReached;
        bool fundsWithdrawn;
        bool campaginEnded;
        mapping(address => uint) contributions;
        address[] contributors;
    }

    uint public campaignCounter;
    mapping(uint => Campaign) public campaigns;
    uint public constant MINIMUM_DURATION = 1 days;

    uint public constant PLATFORM_FEE_PERCENTAGE = 2;
    address payable public immutable platformOwner; // value can be set inside of constructor, after words can't be changed
    uint public platformFeesCollected;

    // events
    event CampaignCreated(
        uint indexed campaignId,
        address indexed creator,
        string title,
        uint goalAmount,
        uint deadline
    );

    event contributionMade(
        uint indexed campaignId,
        address indexed creator,
        uint amount
    );

    event GoalReached(uint indexed campaignId, uint totalAmount);

    event FundsWithdrawn(
        uint indexed campaignId,
        address indexed creator,
        uint amount
    );

    event RefundIssued(
        uint indexed campaignId,
        address indexed contributor,
        uint amount
    );

    event CampaignCancelled(uint indexed campaignId);
    event PlatformFeesWithdrawn(uint amount);

    // modifiers

    modifier campaignExists(uint _campaignId) {
        require(
            _campaignId > 0 && _campaignId <= campaignCounter,
            "Campaign does not exists"
        );
        _;
    }

    modifier onlyCreator(uint _campaignId) {
        require(
            campaigns[_campaignId].creator == msg.sender,
            "Only campaign creator can call this"
        );
        _;
    }

    modifier campaignActive(uint _campaignId) {
        require(!campaigns[_campaignId].campaginEnded, "Campaign has ended");
        _;
    }

    modifier deadlinePassed(uint _campaignId) {
        require(
            block.timestamp >= campaigns[_campaignId].deadline,
            "Campaign deadline has not passed yet."
        );
        _;
    }

    constructor() {
        platformOwner = payable(msg.sender);
    }

    function createCampaign(
        string memory _title,
        string memory _description,
        uint _goalAmount,
        uint _durationInDays
    ) public returns (uint) {
        require(bytes(_title).length > 0, "Title can not be empty");
        require(bytes(_description).length > 0, "Description can not be empty");
        require(_goalAmount > 0, "Goal amount must be greater than 0");
        require(_durationInDays > 0, "Cmpaignmust run for at least 1 day");

        campaignCounter++;
        uint campaignId = campaignCounter;

        Campaign storage newCampaign = campaigns[campaignId];

        newCampaign.creator = payable(msg.sender);
        newCampaign.title = _title;
        newCampaign.description = _description;
        newCampaign.goalAmount = _goalAmount;
        newCampaign.deadline = block.timestamp + (_durationInDays * 1 days);
        newCampaign.amountRaised = 0;
        newCampaign.goalReached = false;
        newCampaign.fundsWithdrawn = false;
        newCampaign.campaginEnded = false;

        emit CampaignCreated(
            campaignId,
            msg.sender,
            _title,
            _goalAmount,
            newCampaign.deadline
        );

        return campaignId;
    }

    function contribute(
        uint _campaignId
    ) public payable campaignExists(_campaignId) campaignActive(_campaignId) {
        require(msg.value > 0, "Contribution must be greater than 0");

        Campaign storage campaign = campaigns[_campaignId];

        if (campaign.contributions[msg.sender] == 0) {
            campaign.contributors.push(msg.sender);
        }

        campaign.contributions[msg.sender] += msg.value;
        campaign.amountRaised += msg.value;

        emit contributionMade(_campaignId, msg.sender, msg.value);

        if (
            campaign.amountRaised >= campaign.goalAmount &&
            !campaign.goalReached
        ) {
            campaign.goalReached = true;
            emit GoalReached(_campaignId, campaign.goalAmount);
        }
    }

    function withdrawFunds(
        uint _campaignId
    )
        public
        campaignExists(_campaignId)
        campaignActive(_campaignId)
        onlyCreator(_campaignId)
    {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.goalReached, "Campaign gola was not reached");
        require(campaign.fundsWithdrawn, "Campaign fund already withdrawn");
        require(campaign.amountRaised > 0, "No funds to withdraw");

        campaign.fundsWithdrawn = true;
        campaign.campaginEnded = true;

        uint platformFee = (campaign.amountRaised * PLATFORM_FEE_PERCENTAGE) /
            100;
        uint creatorAmount = campaign.amountRaised - platformFee;

        platformFeesCollected += platformFee;

        // Transfer funds to collector
        (bool success, ) = campaign.creator.call{value: creatorAmount}("");
        require(success, "Transfer to creator failed");

        emit FundsWithdrawn(_campaignId, campaign.creator, creatorAmount);
    }

    function requestRefunc(
        uint _campaignId
    ) public campaignExists(_campaignId) campaignActive(_campaignId) {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.goalReached, "Campaign gola was not reached");
        require(!campaign.campaginEnded, "Campaign already ended");

        uint contributionAmount = campaign.contributions[msg.sender];
        require(
            contributionAmount > 0,
            "You have no contributions to this campaign"
        );

        campaign.contributions[msg.sender] = 0;
        campaign.amountRaised -= contributionAmount;

        (bool success, ) = payable(msg.sender).call{value: contributionAmount}(
            ""
        );
        require(success, "Refund to contributor is failed");

        emit RefundIssued(_campaignId, msg.sender, contributionAmount);

        if (campaign.amountRaised == 0) {
            campaign.campaginEnded = true;
        }
    }

    function cancelCampaign(
        uint _campaignId
    )
        public
        campaignExists(_campaignId)
        onlyCreator(_campaignId)
        campaignActive(_campaignId)
    {
        Campaign storage campaign = campaigns[_campaignId];
        require(
            campaign.amountRaised == 0,
            "Cannot cancel campaign with contributions"
        );

        campaign.campaginEnded = true;
        emit CampaignCancelled(_campaignId);
    }

    function emergencyRefundAll(
        uint256 _campaignId
    ) public campaignExists(_campaignId) onlyCreator(_campaignId) {
        Campaign storage campaign = campaigns[_campaignId];
        require(!campaign.fundsWithdrawn, "Funds already withdrawn");
        require(campaign.amountRaised > 0, "No funds to refund");

        campaign.campaginEnded = true;

        // Refund all contributors
        for (uint256 i = 0; i < campaign.contributors.length; i++) {
            address contributor = campaign.contributors[i];
            uint256 amount = campaign.contributions[contributor];

            if (amount > 0) {
                campaign.contributions[contributor] = 0;
                (bool success, ) = payable(contributor).call{value: amount}("");

                if (success) {
                    emit RefundIssued(_campaignId, contributor, amount);
                }
            }
        }

        campaign.amountRaised = 0;
    }

    function withdrawPlatformFees() public {
        require(
            msg.sender == platformOwner,
            "Only platform owner can withdraw fees"
        );
        require(platformFeesCollected > 0, "No fees to withdraw");

        uint256 amount = platformFeesCollected;
        platformFeesCollected = 0;

        (bool success, ) = platformOwner.call{value: amount}("");
        require(success, "Platform fee withdrawal failed");

        emit PlatformFeesWithdrawn(amount);
    }

    function getCampaignDetails(
        uint256 _campaignId
    )
        public
        view
        campaignExists(_campaignId)
        returns (
            address creator,
            string memory title,
            string memory description,
            uint256 goalAmount,
            uint256 deadline,
            uint256 amountRaised,
            bool goalReached,
            bool fundsWithdrawn,
            bool campaignEnded,
            uint256 contributorsCount
        )
    {
        Campaign storage campaign = campaigns[_campaignId];
        return (
            campaign.creator,
            campaign.title,
            campaign.description,
            campaign.goalAmount,
            campaign.deadline,
            campaign.amountRaised,
            campaign.goalReached,
            campaign.fundsWithdrawn,
            campaign.campaginEnded,
            campaign.contributors.length
        );
    }

    function isDeadlinePassed(
        uint256 _campaignId
    ) public view campaignExists(_campaignId) returns (bool) {
        return block.timestamp >= campaigns[_campaignId].deadline;
    }

    function getTimeRemaining(
        uint256 _campaignId
    ) public view campaignExists(_campaignId) returns (uint256) {
        if (block.timestamp >= campaigns[_campaignId].deadline) {
            return 0;
        }
        return campaigns[_campaignId].deadline - block.timestamp;
    }

    function getContributors(
        uint256 _campaignId
    ) public view campaignExists(_campaignId) returns (address[] memory) {
        return campaigns[_campaignId].contributors;
    }

    function calculatePlatformFee(
        uint256 _amount
    ) public pure returns (uint256) {
        return (_amount * PLATFORM_FEE_PERCENTAGE) / 100;
    }
}
