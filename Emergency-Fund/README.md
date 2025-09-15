# Community-Driven Disaster Insurance Smart Contract

## Overview

This smart contract implements a decentralized, community-driven disaster insurance system built on the Stacks blockchain. The system allows community members to pool funds together to provide disaster relief and insurance coverage through a democratic voting mechanism.

## Features

### Core Functionality
- **Community Pool**: Members stake STX tokens to join the insurance community
- **Insurance Policies**: Purchase coverage for various disaster types
- **Claim Processing**: File and process insurance claims through community voting
- **Democratic Governance**: Community members vote on claim approvals
- **Voting Power**: Stake-based voting system for fair governance

### Supported Disaster Types
1. Flood
2. Fire
3. Earthquake
4. Hurricane
5. Other

## Contract Constants

### Financial Limits
- **Minimum Premium**: 1 STX
- **Maximum Coverage**: 100,000 STX
- **Approval Threshold**: 66% community approval required
- **Minimum Votes**: 3 votes required for claim processing

### Timing
- **Voting Period**: 144 blocks (~24 hours)

## Data Structures

### Insurance Policies
```clarity
{
  holder: principal,
  premium-paid: uint,
  coverage-amount: uint,
  disaster-types: (list 5 uint),
  start-block: uint,
  end-block: uint,
  status: uint,
  claims-count: uint
}
```

### Insurance Claims
```clarity
{
  policy-id: uint,
  claimant: principal,
  disaster-type: uint,
  damage-amount: uint,
  evidence-hash: (buff 32),
  claim-block: uint,
  voting-end-block: uint,
  status: uint,
  votes-for: uint,
  votes-against: uint,
  total-votes: uint,
  payout-amount: uint
}
```

## Public Functions

### Community Management

#### `join-community`
```clarity
(join-community (stake-amount uint))
```
Join the insurance community by staking STX tokens. Voting power is calculated based on stake amount.

#### `withdraw-stake`
```clarity
(withdraw-stake (amount uint))
```
Withdraw staked tokens from the community pool.

### Insurance Operations

#### `purchase-policy`
```clarity
(purchase-policy (premium uint) (coverage-amount uint) (disaster-types (list 5 uint)) (duration-blocks uint))
```
Purchase an insurance policy by paying a premium. Specify coverage amount, disaster types, and policy duration.

**Parameters:**
- `premium`: Amount to pay for the policy (minimum 1 STX)
- `coverage-amount`: Maximum claim amount (up to 100,000 STX)
- `disaster-types`: List of covered disaster types
- `duration-blocks`: Policy validity period in blocks

#### `file-claim`
```clarity
(file-claim (policy-id uint) (disaster-type uint) (damage-amount uint) (evidence-hash (buff 32)))
```
File an insurance claim against an active policy.

**Parameters:**
- `policy-id`: ID of the insurance policy
- `disaster-type`: Type of disaster being claimed
- `damage-amount`: Amount of damages claimed
- `evidence-hash`: Hash of evidence supporting the claim

### Governance

#### `vote-on-claim`
```clarity
(vote-on-claim (claim-id uint) (approve bool))
```
Vote on pending insurance claims. Only community members with voting power can participate.

#### `process-claim`
```clarity
(process-claim (claim-id uint))
```
Process a claim after the voting period ends. Automatically approves or rejects based on community votes.

## Read-Only Functions

### Information Retrieval
- `get-policy-details (policy-id uint)`: Get policy information
- `get-claim-details (claim-id uint)`: Get claim information
- `get-pool-balance`: Get total community pool balance
- `get-member-stake (member principal)`: Get member's stake amount
- `get-voting-power (member principal)`: Get member's voting power
- `has-voted (claim-id uint) (voter principal)`: Check if member voted on claim
- `get-member-policies (member principal)`: Get member's policy history

### Utility Functions
- `calculate-voting-power (stake-amount uint)`: Calculate voting power from stake
- `is-disaster-type-valid (disaster-type uint)`: Validate disaster type
- `is-policy-active (policy-id uint)`: Check if policy is active

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-NOT-AUTHORIZED | Insufficient permissions |
| 101 | ERR-INSUFFICIENT-FUNDS | Not enough funds |
| 102 | ERR-POLICY-NOT-FOUND | Policy does not exist |
| 103 | ERR-CLAIM-NOT-FOUND | Claim does not exist |
| 104 | ERR-POLICY-EXPIRED | Policy has expired |
| 105 | ERR-CLAIM-ALREADY-PROCESSED | Claim already processed |
| 106 | ERR-INVALID-AMOUNT | Invalid amount specified |
| 107 | ERR-POLICY-ALREADY-EXISTS | Policy already exists |
| 108 | ERR-VOTING-PERIOD-ENDED | Voting period has ended |
| 109 | ERR-ALREADY-VOTED | Member already voted |
| 110 | ERR-MINIMUM-PREMIUM-NOT-MET | Premium below minimum |
| 111 | ERR-INVALID-DISASTER-TYPE | Invalid disaster type |
| 112 | ERR-CLAIM-VOTING-NOT-STARTED | Voting period not ended |
| 113 | ERR-INSUFFICIENT-COMMUNITY-SUPPORT | Not enough votes |

## Usage Examples

### Joining the Community
```clarity
;; Stake 100 STX to join the community
(contract-call? .disaster-insurance join-community u100000000)
```

### Purchasing Insurance
```clarity
;; Buy flood and fire insurance for 50 STX coverage, paying 5 STX premium
(contract-call? .disaster-insurance purchase-policy 
  u5000000          ;; 5 STX premium
  u50000000         ;; 50 STX coverage
  (list u1 u2)      ;; Flood and fire coverage
  u52560            ;; ~1 year duration
)
```

### Filing a Claim
```clarity
;; File a flood damage claim for 30 STX
(contract-call? .disaster-insurance file-claim 
  u1                          ;; Policy ID
  u1                          ;; Flood disaster
  u30000000                   ;; 30 STX damage
  0x1234567890abcdef...       ;; Evidence hash
)
```

### Voting on Claims
```clarity
;; Vote to approve a claim
(contract-call? .disaster-insurance vote-on-claim u1 true)

;; Vote to reject a claim  
(contract-call? .disaster-insurance vote-on-claim u1 false)
```

## Voting Power Calculation

Voting power is calculated as:
```
voting-power = 1 + (stake-amount / 10 STX)
```

For example:
- 10 STX stake = 2 voting power
- 50 STX stake = 6 voting power
- 100 STX stake = 11 voting power

## Security Considerations

### Access Control
- Only policy holders can file claims on their policies
- Only community members with stakes can vote
- Contract owner has emergency functions access

### Financial Safety
- Claims cannot exceed policy coverage amounts
- Pool balance is verified before payouts
- Minimum vote requirements prevent manipulation

### Governance Protection
- 66% approval threshold prevents simple majority attacks
- Voting power tied to financial stake aligns incentives
- Voting period allows adequate time for community review

## Emergency Functions

The contract owner has access to emergency functions:
- `emergency-pause-contract`: Pause contract operations
- `add-emergency-funds`: Add additional funds to the pool

## Deployment Considerations

1. **Initial Pool**: Consider seeding the initial pool with emergency funds
2. **Community Bootstrap**: Establish initial community members with appropriate stakes
3. **Documentation**: Provide clear guidelines for evidence submission
4. **Monitoring**: Implement off-chain monitoring for claim processing