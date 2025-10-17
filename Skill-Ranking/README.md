# Community Talent Assessment & Distribution Protocol

## Overview

The Community Talent Assessment & Distribution Protocol is a decentralized smart contract platform built on the Stacks blockchain that enables community-driven talent evaluation and reward distribution. This protocol allows evaluators to create talent assessments with custom criteria, participants to vote on talent by staking tokens, and automatically handles reward calculations and distributions based on configurable models.

## Core Features

### Decentralized Talent Evaluation
- Create custom talent assessments with up to 10 evaluation criteria
- Set flexible voting periods with block-height based expiration
- Community-driven voting through token staking
- Transparent ranking and reward distribution

### Three Distribution Models

**Achievement Pool**
- Equal distribution of the total reward pool among all ranked participants
- Ideal for recognizing multiple winners equally

**Merit Sharing**
- Participants receive their original stake back as reward
- Suitable for contribution-based recognition

**Performance Multiplier**
- Rewards calculated using predefined multiplier values per criteria
- Enables performance-based differentiation
- Multipliers are percentage-based (e.g., 150 = 150% bonus)

### Flexible Administration
- Assessment creators control their evaluations
- Contract administrator can finalize any assessment
- Built-in refund mechanism for cancelled assessments

## Technical Specifications

### Constants
- Minimum contribution threshold: 1 STX
- Maximum criteria per assessment: 10
- Maximum ranking positions: 5

### Data Structures

**Assessment Registry**
Stores complete assessment information including:
- Creator address
- Assessment title (up to 256 characters)
- Evaluation criteria list
- Total reward pool
- Voting status
- Final rankings
- Expiration block height
- Distribution model
- Optional multiplier configuration

**Participant Votes**
Tracks individual participant contributions:
- Selected criteria choice
- Total staked amount

## Core Functions

### Read-Only Functions

**get-assessment-details**
Retrieves complete information about a specific assessment.

**get-participant-vote**
Fetches voting details for a specific participant in an assessment.

**get-current-block-height**
Returns the current blockchain block height.

**get-next-assessment-id**
Returns the next available assessment ID.

**get-supported-distribution-models**
Lists all available reward distribution models.

**estimate-reward-amount**
Calculates estimated rewards for a participant based on current rankings.

**get-protocol-info**
Returns protocol metadata including total assessments created.

**get-assessment-stats**
Provides statistical information about a specific assessment.

### Public Functions

**create-assessment**
Launches a new talent assessment with specified parameters.

Parameters:
- title: Assessment title (string-ascii 256)
- criteria-list: List of evaluation criteria (list 10 string-ascii 64)
- expiration-height: Voting deadline block height (uint)
- distribution-model: Reward distribution method (string-ascii 20)
- multiplier-config: Optional performance multipliers (optional list 10 uint)

**cast-vote**
Allows participants to vote by staking tokens on specific criteria.

Parameters:
- assessment-id: Target assessment identifier (uint)
- criteria-choice: Selected criteria index (uint)
- staked-amount: Amount of STX to stake (uint)

**finalize-assessment**
Closes voting period after expiration (creator or admin only).

Parameters:
- assessment-id: Assessment to finalize (uint)

**cancel-assessment**
Cancels an active assessment before expiration (creator only).

Parameters:
- assessment-id: Assessment to cancel (uint)

**set-rankings**
Assigns final rankings to assessment criteria (admin only).

Parameters:
- assessment-id: Target assessment (uint)
- rankings: List of ranked criteria indices (list 5 uint)

**claim-reward**
Allows ranked participants to claim their earned rewards.

Parameters:
- assessment-id: Assessment to claim from (uint)

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (100): Caller lacks required permissions
- ERR-ASSESSMENT-EXISTS (101): Assessment ID already in use
- ERR-ASSESSMENT-NOT-FOUND (102): Assessment does not exist
- ERR-ASSESSMENT-CLOSED (103): Assessment no longer accepting votes
- ERR-INSUFFICIENT-FUNDS (104): Insufficient balance for operation
- ERR-ASSESSMENT-FINALIZED (105): Rankings already assigned
- ERR-CANNOT-CLOSE-ACTIVE (106): Cannot finalize before expiration
- ERR-CANNOT-CANCEL-EXPIRED (107): Cannot cancel after expiration
- ERR-INVALID-CRITERIA-LENGTH (108): Invalid number of criteria
- ERR-INVALID-EXPIRATION (109): Expiration must be in future
- ERR-UNSUPPORTED-DISTRIBUTION (110): Unknown distribution model
- ERR-MULTIPLIERS-REQUIRED (111): Multipliers needed for this model
- ERR-CRITERIA-OUT-OF-RANGE (112): Invalid criteria selection
- ERR-VOTING-PERIOD-ENDED (113): Voting deadline passed
- ERR-NO-RANKINGS-PROVIDED (114): Rankings list cannot be empty
- ERR-TOO-MANY-RANKINGS (115): Exceeds maximum ranking positions
- ERR-INVALID-RANKING-VALUE (116): Ranking value out of bounds
- ERR-NOT-RANKED-CONTRIBUTOR (117): Participant not in rankings
- ERR-TRANSFER-FAILED (118): Token transfer unsuccessful
- ERR-ALREADY-CLAIMED (119): Reward already claimed
- ERR-EMPTY-ASSESSMENT-TITLE (120): Title cannot be empty
- ERR-CONTRIBUTION-TOO-LOW (121): Stake below minimum threshold

## Usage Examples

### Creating an Assessment

```clarity
(contract-call? .talent-protocol create-assessment
  "Best Smart Contract Developer 2024"
  (list "Code Quality" "Innovation" "Documentation" "Testing Coverage")
  u150000  ;; Expires at block 150000
  "achievement-pool"
  none)
```

### Casting a Vote

```clarity
(contract-call? .talent-protocol cast-vote
  u1  ;; Assessment ID
  u2  ;; Voting for "Innovation" criteria
  u1000000)  ;; Staking 1 STX
```

### Setting Rankings

```clarity
(contract-call? .talent-protocol set-rankings
  u1  ;; Assessment ID
  (list u2 u1 u4))  ;; Rank Innovation 1st, Code Quality 2nd, Testing Coverage 3rd
```

### Claiming Rewards

```clarity
(contract-call? .talent-protocol claim-reward
  u1)  ;; Assessment ID
```

## Security Considerations

### Access Control
- Assessment creators can cancel their own assessments before expiration
- Contract administrator has elevated privileges for finalization and ranking
- Only ranked participants can claim rewards

### Token Safety
- All staked tokens are held in contract custody
- Automatic refund mechanism for cancelled assessments
- Rewards calculated deterministically based on chosen model

### Validation
- Comprehensive input validation on all public functions
- Block-height based expiration prevents premature actions
- Rankings validated against available criteria

## Deployment

The contract initializes the assessment ID counter to 1 and defines three supported distribution models. The deployer becomes the contract administrator with elevated privileges.