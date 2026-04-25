//SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";


contract MilestoneEscrow is AccessControl {
    using SafeERC20 for IERC20;

    bytes32 public constant SAFE_ROLE = keccak256("SAFE_ROLE");  //converts to a unique number
    bytes32 public constant VERIFIER_ROLE = keccak256("VERIFIER_ROLE"); 

    enum MilestoneStatus {  //Status can be any one of these
        Pending,
        ProofSubmitted,
        Verified,
        Approved,
        Paid
    }

    struct Milestone {   //Structure of the milestone
        uint256 amount;
        string proofURI;
        MilestoneStatus status;
    }

    struct Grant {
        address recipient;
        address token;
        address  verifier;
        uint256 totalFunded;
        uint256 totalPaid;
        Milestone[] milestones; 
    }

    mapping(bytes32 => Grant) public grants;


    // events so frontend or indexers can track whats happening
    event GrantCreated(bytes32 indexed grantId, address recipient);
    event GrantFunded(bytes32 indexed grantId, uint256 amount);
    event ProofSubmitted(bytes32 indexed grantId, uint256 milestoneIndex, string proofURI);
    event MilestoneVerified(bytes32 indexed grantId, uint256 milestoneIndex);
    event DisbursementApproved(bytes32 indexed grantId, uint256 milestoneIndex);
    event MilestonePaid(bytes32 indexed grantId, uint256 milestoneIndex, uint256 amount);
    event ScheduleChangeRequested(bytes32 indexed grantId, string reason);


    //Both admin and safe role on deploy
    constructor(address safe) {
        _grantRole(DEFAULT_ADMIN_ROLE, safe);
        _grantRole(SAFE_ROLE, safe);
    }


    //Safe call this function to set up new grant
    function createGrant(
        bytes32 grantId,
        address recipient,
        address token,
        address verifier,
        uint256[] calldata amounts
    ) external onlyRole(SAFE_ROLE) {
        require(recipient != address(0), "Invalid recipient");
        require(token != address(0), "Invalid token");
        require(verifier != address(0), "Invalid verifier");
        require(amounts.length > 0, "Invalid milestones");
        Grant storage existing = grants[grantId];
require(existing.recipient == address(0), "Grant exists");


        _grantRole(VERIFIER_ROLE, verifier);

        Grant storage g = grants[grantId];
        g.recipient = recipient;
        g.token = token;
        g.verifier = verifier;

        for (uint i= 0; i < amounts.length; i++) {
            g.milestones.push(Milestone({
                amount: amounts[i],
                proofURI: "",
                status: MilestoneStatus.Pending
            }));
        }

        emit GrantCreated(grantId, recipient);
    }

//Anyone can call this function to deposite ERC20 tokens
function fundGrant(
        bytes32 grantId,
        uint256 amount
)
external {
        Grant storage g = grants[grantId];
        require(g.recipient != address(0), "Grant not found");

        IERC20(g.token).safeTransferFrom(msg.sender, address(this), amount);
        g.totalFunded += amount;

        emit GrantFunded(grantId, amount);
}

//recipient submits the proof
function submitProof(
    bytes32 grantId,
    uint256 milestoneIndex,
    string calldata proofURI
) external {
    Grant storage g = grants[grantId];
    require(msg.sender == g.recipient, "Not recipient");
    require(milestoneIndex < g.milestones.length, "Invalid milestone");

    Milestone storage m = g.milestones[milestoneIndex];
    require(m.status != MilestoneStatus.Paid, "Already paid");

   // This resets and resubmits
    m.proofURI = proofURI;
    m.status = MilestoneStatus.ProofSubmitted;

    emit ProofSubmitted(grantId, milestoneIndex, proofURI);
}

//here verifier check and verifies
function verifyMilestone(
    bytes32 grantId,
    uint256 milestoneIndex
) external onlyRole(VERIFIER_ROLE) {
    Grant storage g = grants[grantId];
    require(milestoneIndex < g.milestones.length, "Invalid milestone");

    Milestone storage m = g.milestones[milestoneIndex];
    require(m.status == MilestoneStatus.ProofSubmitted, "Proof not submitted");

    m.status = MilestoneStatus.Verified;

    emit MilestoneVerified(grantId, milestoneIndex);
}

//safe approves after Verification 

function approveDisbursement(
    bytes32 grantId,
    uint256 milestoneIndex
) external onlyRole(SAFE_ROLE) {
    Grant storage g = grants[grantId];
    require(milestoneIndex < g.milestones.length, "Invalid milestone");

    Milestone storage m = g.milestones[milestoneIndex];
    require(m.status == MilestoneStatus.Verified, "Not verified");

    m.status = MilestoneStatus.Approved;

    emit DisbursementApproved(grantId, milestoneIndex);
}


//actual payment also checks balance before sending
function disburse(
    bytes32 grantId,
    uint256 milestoneIndex
) external onlyRole(SAFE_ROLE) {
    Grant storage g = grants[grantId];
    require(milestoneIndex < g.milestones.length, "Invalid milestone");

//milestone goes in order
    if (milestoneIndex > 0) {
        require(
            g.milestones[milestoneIndex - 1].status == MilestoneStatus.Paid,
            "Previous milestone not paid"
        );
    }

    Milestone storage m = g.milestones[milestoneIndex];
    require(m.status == MilestoneStatus.Approved, "Not approved");

    uint256 amount = m.amount;

    //Checks if have enough tokens
    require(
        g.totalFunded - g.totalPaid >= amount,
        "Insufficient escrow balance"
    );

    m.status = MilestoneStatus.Paid;
    g.totalPaid += amount;


    //sends tokens to recipient
    IERC20(g.token).safeTransfer(g.recipient, amount);

    emit MilestonePaid(grantId, milestoneIndex, amount);
}


//recipient can request change in this
function requestScheduleChange(
    bytes32 grantId,
    string calldata reason
) external {
    Grant storage g = grants[grantId];
    require(msg.sender == g.recipient, "Not recipient");

    emit ScheduleChangeRequested(grantId, reason);
}





























    
   

}





