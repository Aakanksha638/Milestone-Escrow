// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {MilestoneEscrow} from "../src/MilestoneEscrow.sol";
import {MockERC20} from "../src/MockERC20.sol";

contract MilestoneEscrowTest is Test {

    MilestoneEscrow escrow;
    MockERC20 token;

    // fake wallets/address
    address safe      = makeAddr("safe");
    address recipient = makeAddr("recipient");
    address verifier  = makeAddr("verifier");
    address funder    = makeAddr("funder");

    //using keccak so grantId looks realistic
    bytes32 grantId = keccak256("grant1");
    uint256[] amounts;

    function setUp() public {
        // deploy fresh contracts to each test
        token  = new MockERC20();
        escrow = new MilestoneEscrow(safe);

        // 3 milestones with different amounts
        amounts.push(100e18);
        amounts.push(200e18);
        amounts.push(300e18);

        // here safe creates the grant & vm.prank pretends to be safe for one call
        vm.prank(safe);
        escrow.createGrant(grantId, recipient, address(token), verifier, amounts);

        // mint tokens to funder and approve
        token.mint(funder, 1000e18);
        vm.prank(funder);
        token.approve(address(escrow), 1000e18);

        // fund enough
        vm.prank(funder);
        escrow.fundGrant(grantId, 600e18);
    }

    //happy path if evertying works as expected
    function test_HappyPath_Milestone0() public {
        // recipient submits proof
        vm.prank(recipient);
        escrow.submitProof(grantId, 0, "ipfs://proof0");

        // verifier verifies
        vm.prank(verifier);
        escrow.verifyMilestone(grantId, 0);

        // safe approves grant
        vm.prank(safe);
        escrow.approveDisbursement(grantId, 0);

        // safe disburses grant
        vm.prank(safe);
        escrow.disburse(grantId, 0);

        // check if recipient got paid
        assertEq(token.balanceOf(recipient), 100e18);
    }

    //verification and approval resets
    function test_CannotDisburse_OutOfOrder() public {
        
        //goes through verify and approve milestone0
        vm.prank(recipient);
        escrow.submitProof(grantId, 1, "ipfs://proof1");

        vm.prank(verifier);
        escrow.verifyMilestone(grantId, 1);

        vm.prank(safe);
        escrow.approveDisbursement(grantId, 1);

        
        vm.prank(safe);
        vm.expectRevert("Previous milestone not paid");
        escrow.disburse(grantId, 1);
    }

   //verification and approval should reset
    function test_ResubmitProof_ResetsStatus() public {

        //goes through milestone0
        vm.prank(recipient);
        escrow.submitProof(grantId, 0, "ipfs://proof0");

        vm.prank(verifier);
        escrow.verifyMilestone(grantId, 0);

        vm.prank(safe);
        escrow.approveDisbursement(grantId, 0);

        //recipient resubmits because approval was rest
        vm.prank(recipient);
        escrow.submitProof(grantId, 0, "ipfs://proof0-v2");

       
        vm.prank(safe);
        vm.expectRevert("Not approved");
        escrow.disburse(grantId, 0);
    }

    //payout fails because no enough tokens
    function test_Disburse_Fails_IfUnderfunded() public {
        
        bytes32 grantId2 = keccak256("grant2");
        uint256[] memory bigAmounts = new uint256[](1);
        bigAmounts[0] = 9999e18; // way more than funded

        vm.prank(safe);
        escrow.createGrant(grantId2, recipient, address(token), verifier, bigAmounts);

        //fund small amount
        token.mint(funder, 100e18);
        vm.prank(funder);
        token.approve(address(escrow), 100e18);
        vm.prank(funder);
        escrow.fundGrant(grantId2, 100e18);


        //goes through whole flow
        vm.prank(recipient);
        escrow.submitProof(grantId2, 0, "ipfs://proof");

        vm.prank(verifier);
        escrow.verifyMilestone(grantId2, 0);

        vm.prank(safe);
        escrow.approveDisbursement(grantId2, 0);

        vm.prank(safe);
        vm.expectRevert("Insufficient escrow balance");
        escrow.disburse(grantId2, 0);
    }


    // random person cant submit proof, only recipient can
    function test_AccessControl_OnlyRecipientCanSubmitProof() public {
        vm.prank(funder); // wrong caller
        vm.expectRevert("Not recipient");
        escrow.submitProof(grantId, 0, "ipfs://fake");
    }
// random person cant verify, only assigned verifier can
    function test_AccessControl_OnlyVerifierCanVerify() public {
        vm.prank(recipient);
        escrow.submitProof(grantId, 0, "ipfs://proof0");

        vm.prank(funder); // wrong caller
        vm.expectRevert();
        escrow.verifyMilestone(grantId, 0);
    }


    // random person cant disburse, only safe can
    function test_AccessControl_OnlySafeCanDisburse() public {
        vm.prank(recipient); // wrong caller
        vm.expectRevert();
        escrow.disburse(grantId, 0);
    }
}