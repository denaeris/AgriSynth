# AgriSynth

A Clarity smart contract platform built on Stacks that captures innovation across vertical farming, cultivated proteins, and next-generation food supply chain technology. AgriSynth enables project registration, milestone-based funding disbursement, immutable supply chain tracking, and community governance for agri-tech innovators.

---

## Features

- **Project Registry** — Register agri-tech projects across five categories: vertical farming, cultivated protein, supply chain, agri-robotics, and precision agriculture. Projects move through a lifecycle of pending, active, paused, completed, or cancelled states.
- **Milestone-Based Funding** — Projects define up to ten milestones with defined payout amounts. Funds are released only upon contract-owner approval, with a 2.5% platform fee deducted from each payout.
- **Investment Engine** — Investors commit STX directly to active projects. Investments accumulate on-chain and are refundable if a project is cancelled.
- **Supply Chain Tracking** — Operators create product batches and log custody handoffs with location and status at each step. An append-only custody log provides full traceability. Batches can be recalled at any point.
- **Community Governance** — Verified operators submit and vote on proposals during a fixed ~7-day voting window. The contract owner finalizes proposals after the window closes.
- **Treasury Management** — Platform fees accumulate in a contract treasury. The contract owner can withdraw collected fees at any time.

---

## Contract Architecture

### Status Codes

**Project Status**

| Constant | Value | Meaning |
|---|---|---|
| `STATUS-PENDING` | 0 | Awaiting activation |
| `STATUS-ACTIVE` | 1 | Open for investment |
| `STATUS-PAUSED` | 2 | Temporarily halted |
| `STATUS-COMPLETED` | 3 | Finished |
| `STATUS-CANCELLED` | 4 | Cancelled; refunds available |

**Milestone Status**

| Constant | Value | Meaning |
|---|---|---|
| `MILESTONE-PENDING` | 0 | Not yet submitted |
| `MILESTONE-SUBMITTED` | 1 | Awaiting review |
| `MILESTONE-APPROVED` | 2 | Approved (legacy; payout transitions to PAID) |
| `MILESTONE-REJECTED` | 3 | Rejected; resubmission required |
| `MILESTONE-PAID` | 4 | Payout released |

**Batch Status**

| Constant | Value | Meaning |
|---|---|---|
| `BATCH-CREATED` | 0 | Registered |
| `BATCH-IN-TRANSIT` | 1 | En route |
| `BATCH-RECEIVED` | 2 | Delivered |
| `BATCH-VERIFIED` | 3 | Quality verified |
| `BATCH-RECALLED` | 4 | Recalled |

### Platform Parameters

| Parameter | Value |
|---|---|
| Platform fee | 2.5% (250 basis points) |
| Maximum milestones per project | 10 |
| Minimum investment | 1,000,000 micro-STX (1 STX) |
| Voting period | 1,008 blocks (~7 days) |

---

## Contract Functions

### Operator Management

#### `register-operator`
```
(register-operator (name (string-ascii 60)) (specialty uint))
```
Registers the transaction sender as a verified agri-tech operator. The `specialty` must be a valid category value (1–5). Each principal can register only once.

#### `deactivate-operator`
```
(deactivate-operator (operator principal))
```
Owner only. Deactivates a registered operator, revoking their ability to log custody events, vote, and create proposals.

#### `reactivate-operator`
```
(reactivate-operator (operator principal))
```
Owner only. Restores an operator to active status.

#### `get-operator` (read-only)
```
(get-operator (operator principal))
```
Returns the operator record for the given principal, or `none`.

#### `is-active-operator` (read-only)
```
(is-active-operator (operator principal))
```
Returns `true` if the operator exists and is active.

---

### Project Registry

#### `register-project`
```
(register-project (name (string-ascii 80)) (description (string-ascii 256)) (category uint) (funding-goal uint))
```
Registers a new project in `STATUS-PENDING`. Returns the assigned `project-id`. The `category` must be a valid value (1–5) and `funding-goal` must be greater than zero.

#### `activate-project`
```
(activate-project (project-id uint))
```
Owner only. Transitions a pending project to `STATUS-ACTIVE`, making it open for investment.

#### `pause-project`
```
(pause-project (project-id uint))
```
Project owner only. Pauses an active project, preventing new investments.

#### `resume-project`
```
(resume-project (project-id uint))
```
Project owner only. Resumes a paused project back to active status.

#### `complete-project`
```
(complete-project (project-id uint))
```
Owner only. Marks an active project as completed.

#### `cancel-project`
```
(cancel-project (project-id uint))
```
Owner only. Cancels a project that is not already completed or cancelled. Investors may then claim refunds.

#### `get-project` (read-only)
```
(get-project (project-id uint))
```
Returns the full project record.

#### `get-total-projects` (read-only)
Returns the total number of projects ever registered.

---

### Milestone Management

#### `add-milestone`
```
(add-milestone (project-id uint) (title (string-ascii 80)) (description (string-ascii 256)) (payout-amount uint))
```
Project owner only. Adds a milestone to a project that is not cancelled or completed. A project may have at most 10 milestones. Returns the `milestone-index` assigned.

#### `submit-milestone`
```
(submit-milestone (project-id uint) (milestone-index uint))
```
Project owner only. Submits a pending milestone for contract-owner review.

#### `approve-milestone`
```
(approve-milestone (project-id uint) (milestone-index uint))
```
Owner only. Approves a submitted milestone. Transfers the net payout (payout amount minus 2.5% fee) to the project owner and credits the fee to the treasury. The milestone transitions to `MILESTONE-PAID`.

#### `reject-milestone`
```
(reject-milestone (project-id uint) (milestone-index uint))
```
Owner only. Rejects a submitted milestone, returning it to `MILESTONE-REJECTED` status for rework and resubmission.

#### `get-milestone` (read-only)
```
(get-milestone (project-id uint) (milestone-index uint))
```
Returns the milestone record for the given project and index.

---

### Investment Engine

#### `invest`
```
(invest (project-id uint) (amount uint))
```
Transfers `amount` micro-STX from the sender to the contract and records the investment against the project. The project must be active and the amount must be at least 1 STX (1,000,000 micro-STX). Subsequent investments by the same address are added to the existing record.

#### `claim-refund`
```
(claim-refund (project-id uint))
```
Allows an investor to reclaim their invested STX when a project has been cancelled. Each investor can claim only once.

#### `get-investment` (read-only)
```
(get-investment (project-id uint) (investor principal))
```
Returns the investment record for a given project and investor.

#### `get-investor-count` (read-only)
```
(get-investor-count (project-id uint))
```
Returns the number of unique investors in a project.

#### `is-funded` (read-only)
```
(is-funded (project-id uint))
```
Returns `true` if the project's funded amount has reached or exceeded its funding goal.

---

### Supply Chain Tracking

#### `create-batch`
```
(create-batch (project-id uint) (origin (string-ascii 80)) (product-type (string-ascii 80)) (quantity uint) (unit (string-ascii 16)))
```
Creates a new supply chain batch associated with a project. Callable by active operators or the project owner. Returns the assigned `batch-id`.

#### `log-custody`
```
(log-custody (batch-id uint) (location (string-ascii 80)) (note (string-ascii 128)) (new-status uint))
```
Active operators only. Records a custody handoff event for a batch. The `new-status` must be one of `BATCH-IN-TRANSIT` (1), `BATCH-RECEIVED` (2), or `BATCH-VERIFIED` (3). Cannot be called on a recalled batch. Returns the step index written.

#### `recall-batch`
```
(recall-batch (batch-id uint) (reason (string-ascii 128)))
```
Callable by the contract owner or any active operator. Marks a batch as recalled and appends a custody entry with the recall reason.

#### `get-batch` (read-only)
```
(get-batch (batch-id uint))
```
Returns the batch record.

#### `get-custody-log` (read-only)
```
(get-custody-log (batch-id uint) (step uint))
```
Returns the custody entry at the given step for a batch.

#### `get-batch-step` (read-only)
```
(get-batch-step (batch-id uint))
```
Returns the current custody step count for a batch.

#### `get-total-batches` (read-only)
Returns the total number of batches ever created.

---

### Governance

#### `create-proposal`
```
(create-proposal (title (string-ascii 80)) (description (string-ascii 256)))
```
Active operators only. Submits a governance proposal. The voting window is set to the current block height plus 1,008 blocks. Returns the assigned `proposal-id`.

#### `cast-vote`
```
(cast-vote (proposal-id uint) (in-favor bool))
```
Active operators only. Casts one vote on an open proposal. Each operator may vote only once per proposal. Votes are weight 1.

#### `finalize-proposal`
```
(finalize-proposal (proposal-id uint))
```
Owner only. Finalizes a proposal after its voting period has ended. Sets `passed` to `true` if yes votes exceed no votes. A proposal can only be finalized once.

#### `get-proposal` (read-only)
```
(get-proposal (proposal-id uint))
```
Returns the proposal record.

#### `get-vote` (read-only)
```
(get-vote (proposal-id uint) (voter principal))
```
Returns the vote record for a given proposal and voter.

#### `proposal-is-open` (read-only)
```
(proposal-is-open (proposal-id uint))
```
Returns `true` if the current block height is within the proposal's voting window.

---

### Treasury

#### `withdraw-treasury`
```
(withdraw-treasury (amount uint))
```
Owner only. Transfers `amount` micro-STX from the accumulated platform fee treasury to the contract owner's address.

#### `get-treasury-balance` (read-only)
Returns the current accumulated platform fee balance in micro-STX.

---

### Platform Statistics

#### `get-platform-stats` (read-only)
Returns a summary tuple containing:
- `total-projects` — cumulative project registrations
- `total-batches` — cumulative batch creations
- `next-project-id` — next project ID to be assigned
- `next-batch-id` — next batch ID to be assigned
- `next-proposal-id` — next proposal ID to be assigned
- `treasury-balance` — current fee treasury balance
- `current-block` — current Stacks block height

---

## Error Codes

| Code | Constant | Description |
|---|---|---|
| u100 | `ERR-NOT-OWNER` | Caller is not the contract owner |
| u101 | `ERR-NOT-FOUND` | Requested record does not exist |
| u102 | `ERR-UNAUTHORIZED` | Caller lacks permission |
| u103 | `ERR-ALREADY-EXISTS` | Record already exists or action already taken |
| u104 | `ERR-INVALID-PARAMS` | One or more parameters are invalid |
| u105 | `ERR-INSUFFICIENT-FUNDS` | Insufficient STX balance or funded amount |
| u106 | `ERR-MILESTONE-NOT-READY` | Milestone is not in the expected status for this action |
| u107 | `ERR-PROJECT-INACTIVE` | Project is not in the required state |
| u108 | `ERR-ALREADY-VOTED` | Caller has already voted on this proposal |
| u109 | `ERR-VOTE-CLOSED` | Voting period has ended or not yet ended |
| u110 | `ERR-BATCH-NOT-FOUND` | Supply chain batch does not exist |
| u111 | `ERR-TRANSFER-FAILED` | STX transfer failed |
| u112 | `ERR-MAX-MILESTONES` | Project has reached the 10-milestone limit |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org/) v18 or later (for Clarinet JS SDK tests)
- A funded Stacks testnet or mainnet wallet

### Install Clarinet

```bash
brew install clarinet
```

Or via the installer script:

```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin
```

Verify the installation:

```bash
clarinet --version
```

### Clone and Set Up the Project

```bash
git clone https://github.com/your-org/agrisynth.git
cd agrisynth
```

### Project Structure

```
agrisynth/
  contracts/
    agrisynth.clar
  tests/
    agrisynth.test.ts
  Clarinet.toml
  package.json
```

### Check the Contract

```bash
clarinet check
```

---

## Testing

Run the full test suite in the Clarinet console or with the JS SDK:

```bash
clarinet test
```

To open an interactive console with the contract deployed in a simulated environment:

```bash
clarinet console
```

Example console interactions:

```clarity
;; Register as an operator
(contract-call? .agrisynth register-operator "GreenOps" u1)

;; Register a project
(contract-call? .agrisynth register-project "VertiFarm Alpha" "Indoor leafy greens at scale" u1 u50000000000)

;; Activate the project (as contract owner)
(contract-call? .agrisynth activate-project u1)

;; Invest in the project
(contract-call? .agrisynth invest u1 u5000000000)
```

---

## Deployment

### Testnet Deployment

1. Add your testnet deployer account to `Clarinet.toml`:

```toml
[accounts.deployer]
mnemonic = "your twenty four word mnemonic phrase here"
balance = 100_000_000_000
```

2. Deploy to testnet using the Stacks CLI or Hiro Platform:

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Confirm the deployment by looking up your contract on the [Stacks Explorer](https://explorer.hiro.so/?chain=testnet).

### Mainnet Deployment

1. Ensure your deployer wallet holds sufficient STX to cover transaction fees.

2. Generate and review the mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

4. Record the deployed contract address. The `CONTRACT-OWNER` is permanently set to the deployer's principal at deploy time and controls owner-gated functions including project activation, milestone approval, operator management, proposal finalization, and treasury withdrawal.

---

## Security Considerations

- The `CONTRACT-OWNER` constant is bound to `tx-sender` at deployment and cannot be changed. Secure the deployer key accordingly.
- Milestone payouts require the project's `funded-amount` to cover the payout. Ensure sufficient funds are invested before approving milestones.
- The `claim-refund` function transfers funds back to the caller's address. It can only be invoked after a project is cancelled and only once per investor.
- Supply chain custody logs are append-only. No entry can be modified after it is written.
- Governance votes are final once cast; there is no mechanism to change a vote.

---

## License

MIT