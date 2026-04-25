# MilestoneEscrow

## What is this?
A smart contract escrow system where grants are paid out milestone by milestone.
A Safe (multisig) controls the grant creation and payments, a Verifier checks
the recipient's proof of work, and only then does the contract release tokens.
No milestone can be skipped — they must be completed in order.

## How to set up

1. Install WSL (if on Windows)
2. Install Foundry inside WSL:
   curl -L https://foundry.paradigm.xyz | bash
   foundryup
3. Clone the repo and go into the folder
4. Install dependencies:
   forge install OpenZeppelin/openzeppelin-contracts
5. Add remapping to foundry.toml:
   remappings = ["@openzeppelin/=lib/openzeppelin-contracts/"]
6. Build:
   forge build

## How to run tests
forge test -v

## Project structure
src/
  MilestoneEscrow.sol   — main escrow contract
  MockERC20.sol         — fake token used only for testing
test/
  MilestoneEscrow.t.sol — all tests
