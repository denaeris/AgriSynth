;; AgriSynth
;; A smart contract platform capturing innovation across vertical farming,
;; cultivated proteins, and next-gen food supply chain technology.
;; Enables project registration, milestone-based funding, supply chain tracking,
;; and community governance for agri-tech innovators.

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

(define-constant ERR-NOT-OWNER              (err u100))
(define-constant ERR-NOT-FOUND              (err u101))
(define-constant ERR-UNAUTHORIZED           (err u102))
(define-constant ERR-ALREADY-EXISTS         (err u103))
(define-constant ERR-INVALID-PARAMS         (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS     (err u105))
(define-constant ERR-MILESTONE-NOT-READY    (err u106))
(define-constant ERR-PROJECT-INACTIVE       (err u107))
(define-constant ERR-ALREADY-VOTED          (err u108))
(define-constant ERR-VOTE-CLOSED            (err u109))
(define-constant ERR-BATCH-NOT-FOUND        (err u110))
(define-constant ERR-TRANSFER-FAILED        (err u111))
(define-constant ERR-MAX-MILESTONES         (err u112))

;; Project categories
(define-constant CATEGORY-VERTICAL-FARMING   u1)
(define-constant CATEGORY-CULTIVATED-PROTEIN u2)
(define-constant CATEGORY-SUPPLY-CHAIN       u3)
(define-constant CATEGORY-AGRI-ROBOTICS      u4)
(define-constant CATEGORY-PRECISION-AG       u5)

;; Project status codes
(define-constant STATUS-PENDING   u0)
(define-constant STATUS-ACTIVE    u1)
(define-constant STATUS-PAUSED    u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)

;; Milestone status codes
(define-constant MILESTONE-PENDING   u0)
(define-constant MILESTONE-SUBMITTED u1)
(define-constant MILESTONE-APPROVED  u2)
(define-constant MILESTONE-REJECTED  u3)
(define-constant MILESTONE-PAID      u4)

;; Supply-chain batch status codes
(define-constant BATCH-CREATED    u0)
(define-constant BATCH-IN-TRANSIT u1)
(define-constant BATCH-RECEIVED   u2)
(define-constant BATCH-VERIFIED   u3)
(define-constant BATCH-RECALLED   u4)

;; Platform fee in basis points (250 = 2.5%)
(define-constant PLATFORM-FEE-BPS u250)

;; Maximum milestones per project
(define-constant MAX-MILESTONES u10)

;; Minimum investment amount (in micro-STX)
(define-constant MIN-INVESTMENT u1000000)

;; Voting period in blocks (~7 days at ~10 min/block)
(define-constant VOTE-PERIOD-BLOCKS u1008)

;; ============================================================
;; DATA VARIABLES
;; ============================================================

(define-data-var next-project-id  uint u1)
(define-data-var next-batch-id    uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var treasury-balance uint u0)
(define-data-var total-projects   uint u0)
(define-data-var total-batches    uint u0)

;; ============================================================
;; DATA MAPS
;; ============================================================

;; Core project registry
(define-map projects
  { project-id: uint }
  {
    owner:           principal,
    name:            (string-ascii 80),
    description:     (string-ascii 256),
    category:        uint,
    status:          uint,
    funding-goal:    uint,
    funded-amount:   uint,
    milestone-count: uint,
    created-at:      uint,
    updated-at:      uint
  }
)

;; Milestones attached to a project
(define-map milestones
  { project-id: uint, milestone-index: uint }
  {
    title:         (string-ascii 80),
    description:   (string-ascii 256),
    payout-amount: uint,
    status:        uint,
    submitted-at:  uint,
    approved-at:   uint,
    approver:      (optional principal)
  }
)

;; Investment records per (project, investor)
(define-map investments
  { project-id: uint, investor: principal }
  {
    amount:      uint,
    invested-at: uint,
    claimed:     bool
  }
)

;; Investor headcount per project
(define-map project-investor-count
  { project-id: uint }
  { count: uint }
)

;; Supply chain batch records
(define-map supply-batches
  { batch-id: uint }
  {
    project-id:   uint,
    origin:       (string-ascii 80),
    product-type: (string-ascii 80),
    quantity:     uint,
    unit:         (string-ascii 16),
    status:       uint,
    created-by:   principal,
    created-at:   uint,
    updated-at:   uint
  }
)

;; Append-only custody log per batch
(define-map batch-custody
  { batch-id: uint, step: uint }
  {
    handler:   principal,
    location:  (string-ascii 80),
    note:      (string-ascii 128),
    timestamp: uint
  }
)

;; Current custody step index per batch
(define-map batch-custody-step
  { batch-id: uint }
  { current-step: uint }
)

;; Governance proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer:    principal,
    title:       (string-ascii 80),
    description: (string-ascii 256),
    vote-yes:    uint,
    vote-no:     uint,
    vote-end:    uint,
    executed:    bool,
    passed:      bool
  }
)

;; One vote per (proposal, voter)
(define-map votes
  { proposal-id: uint, voter: principal }
  { in-favor: bool, weight: uint }
)

;; Verified agri-tech operators (supply chain verifiers, governance participants)
(define-map operators
  { operator: principal }
  {
    name:          (string-ascii 60),
    specialty:     uint,
    active:        bool,
    registered-at: uint
  }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (project-exists (project-id uint))
  (is-some (map-get? projects { project-id: project-id }))
)

(define-private (get-project-status (project-id uint))
  (default-to STATUS-CANCELLED
    (get status (map-get? projects { project-id: project-id })))
)

(define-private (is-project-owner (project-id uint) (caller principal))
  (match (map-get? projects { project-id: project-id })
    proj (is-eq (get owner proj) caller)
    false
  )
)

(define-private (calculate-fee (amount uint))
  (/ (* amount PLATFORM-FEE-BPS) u10000)
)

(define-private (valid-category (cat uint))
  (or
    (is-eq cat CATEGORY-VERTICAL-FARMING)
    (or
      (is-eq cat CATEGORY-CULTIVATED-PROTEIN)
      (or
        (is-eq cat CATEGORY-SUPPLY-CHAIN)
        (or
          (is-eq cat CATEGORY-AGRI-ROBOTICS)
          (is-eq cat CATEGORY-PRECISION-AG)
        )
      )
    )
  )
)

;; ============================================================
;; OPERATOR MANAGEMENT
;; ============================================================

;; Register as a verified agri-tech operator
(define-public (register-operator
    (name      (string-ascii 60))
    (specialty uint))
  (begin
    (asserts! (valid-category specialty)   ERR-INVALID-PARAMS)
    (asserts! (> (len name) u0)            ERR-INVALID-PARAMS)
    (asserts! (is-none (map-get? operators { operator: tx-sender }))
              ERR-ALREADY-EXISTS)
    (map-set operators
      { operator: tx-sender }
      {
        name:          name,
        specialty:     specialty,
        active:        true,
        registered-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Contract owner can deactivate a rogue operator
(define-public (deactivate-operator (operator principal))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? operators { operator: operator })
      op (begin
            (map-set operators
              { operator: operator }
              (merge op { active: false }))
            (ok true))
      ERR-NOT-FOUND
    )
  )
)

;; Contract owner can reactivate an operator
(define-public (reactivate-operator (operator principal))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? operators { operator: operator })
      op (begin
            (map-set operators
              { operator: operator }
              (merge op { active: true }))
            (ok true))
      ERR-NOT-FOUND
    )
  )
)

(define-read-only (get-operator (operator principal))
  (map-get? operators { operator: operator })
)

(define-read-only (is-active-operator (operator principal))
  (match (map-get? operators { operator: operator })
    op (get active op)
    false
  )
)

;; ============================================================
;; PROJECT REGISTRY
;; ============================================================

;; Register a new agri-tech innovation project
(define-public (register-project
    (name         (string-ascii 80))
    (description  (string-ascii 256))
    (category     uint)
    (funding-goal uint))
  (let ((project-id (var-get next-project-id)))
    (asserts! (valid-category category) ERR-INVALID-PARAMS)
    (asserts! (> funding-goal u0)       ERR-INVALID-PARAMS)
    (asserts! (> (len name) u0)         ERR-INVALID-PARAMS)
    (map-set projects
      { project-id: project-id }
      {
        owner:           tx-sender,
        name:            name,
        description:     description,
        category:        category,
        status:          STATUS-PENDING,
        funding-goal:    funding-goal,
        funded-amount:   u0,
        milestone-count: u0,
        created-at:      stacks-block-height,
        updated-at:      stacks-block-height
      }
    )
    (map-set project-investor-count { project-id: project-id } { count: u0 })
    (var-set next-project-id (+ project-id u1))
    (var-set total-projects  (+ (var-get total-projects) u1))
    (ok project-id)
  )
)

;; Contract owner activates a project after due diligence
(define-public (activate-project (project-id uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (is-eq (get status proj) STATUS-PENDING) ERR-INVALID-PARAMS)
              (map-set projects
                { project-id: project-id }
                (merge proj {
                  status:     STATUS-ACTIVE,
                  updated-at: stacks-block-height
                }))
              (ok true))
      ERR-NOT-FOUND
    )
  )
)

;; Project owner pauses their project (stops new investments)
(define-public (pause-project (project-id uint))
  (begin
    (asserts! (is-project-owner project-id tx-sender) ERR-UNAUTHORIZED)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (is-eq (get status proj) STATUS-ACTIVE) ERR-INVALID-PARAMS)
              (map-set projects
                { project-id: project-id }
                (merge proj {
                  status:     STATUS-PAUSED,
                  updated-at: stacks-block-height
                }))
              (ok true))
      ERR-NOT-FOUND
    )
  )
)

;; Project owner resumes a paused project
(define-public (resume-project (project-id uint))
  (begin
    (asserts! (is-project-owner project-id tx-sender) ERR-UNAUTHORIZED)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (is-eq (get status proj) STATUS-PAUSED) ERR-INVALID-PARAMS)
              (map-set projects
                { project-id: project-id }
                (merge proj {
                  status:     STATUS-ACTIVE,
                  updated-at: stacks-block-height
                }))
              (ok true))
      ERR-NOT-FOUND
    )
  )
)

;; Contract owner marks a project complete
(define-public (complete-project (project-id uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (is-eq (get status proj) STATUS-ACTIVE) ERR-INVALID-PARAMS)
              (map-set projects
                { project-id: project-id }
                (merge proj {
                  status:     STATUS-COMPLETED,
                  updated-at: stacks-block-height
                }))
              (ok true))
      ERR-NOT-FOUND
    )
  )
)

;; Contract owner cancels a project; investors may then claim refunds
(define-public (cancel-project (project-id uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (not (is-eq (get status proj) STATUS-COMPLETED)) ERR-INVALID-PARAMS)
              (asserts! (not (is-eq (get status proj) STATUS-CANCELLED))  ERR-INVALID-PARAMS)
              (map-set projects
                { project-id: project-id }
                (merge proj {
                  status:     STATUS-CANCELLED,
                  updated-at: stacks-block-height
                }))
              (ok true))
      ERR-NOT-FOUND
    )
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-total-projects)
  (var-get total-projects)
)

;; ============================================================
;; MILESTONE MANAGEMENT
;; ============================================================

;; Add a milestone to a non-terminal project (project owner only)
(define-public (add-milestone
    (project-id    uint)
    (title         (string-ascii 80))
    (description   (string-ascii 256))
    (payout-amount uint))
  (begin
    (asserts! (is-project-owner project-id tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> payout-amount u0) ERR-INVALID-PARAMS)
    (asserts! (> (len title) u0)   ERR-INVALID-PARAMS)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (not (is-eq (get status proj) STATUS-CANCELLED)) ERR-PROJECT-INACTIVE)
              (asserts! (not (is-eq (get status proj) STATUS-COMPLETED))  ERR-PROJECT-INACTIVE)
              (let ((milestone-idx (get milestone-count proj)))
                (asserts! (< milestone-idx MAX-MILESTONES) ERR-MAX-MILESTONES)
                (map-set milestones
                  { project-id: project-id, milestone-index: milestone-idx }
                  {
                    title:         title,
                    description:   description,
                    payout-amount: payout-amount,
                    status:        MILESTONE-PENDING,
                    submitted-at:  u0,
                    approved-at:   u0,
                    approver:      none
                  }
                )
                (map-set projects
                  { project-id: project-id }
                  (merge proj {
                    milestone-count: (+ milestone-idx u1),
                    updated-at:      stacks-block-height
                  }))
                (ok milestone-idx)
              ))
      ERR-NOT-FOUND
    )
  )
)

;; Project owner submits a pending milestone for review
(define-public (submit-milestone
    (project-id      uint)
    (milestone-index uint))
  (begin
    (asserts! (is-project-owner project-id tx-sender) ERR-UNAUTHORIZED)
    (match (map-get? milestones { project-id: project-id, milestone-index: milestone-index })
      ms (begin
            (asserts! (is-eq (get status ms) MILESTONE-PENDING) ERR-INVALID-PARAMS)
            (map-set milestones
              { project-id: project-id, milestone-index: milestone-index }
              (merge ms {
                status:       MILESTONE-SUBMITTED,
                submitted-at: stacks-block-height
              }))
            (ok true))
      ERR-NOT-FOUND
    )
  )
)

;; Contract owner approves a submitted milestone and releases payout minus fee
(define-public (approve-milestone
    (project-id      uint)
    (milestone-index uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? milestones { project-id: project-id, milestone-index: milestone-index })
      ms (begin
            (asserts! (is-eq (get status ms) MILESTONE-SUBMITTED) ERR-MILESTONE-NOT-READY)
            (match (map-get? projects { project-id: project-id })
              proj (let (
                      (payout     (get payout-amount ms))
                      (fee        (calculate-fee payout))
                      (net-payout (- payout fee))
                      (proj-owner (get owner proj))
                    )
                      (asserts! (>= (get funded-amount proj) payout) ERR-INSUFFICIENT-FUNDS)
                      (try! (as-contract (stx-transfer? net-payout tx-sender proj-owner)))
                      (var-set treasury-balance (+ (var-get treasury-balance) fee))
                      (map-set projects
                        { project-id: project-id }
                        (merge proj {
                          funded-amount: (- (get funded-amount proj) payout),
                          updated-at:    stacks-block-height
                        }))
                      (map-set milestones
                        { project-id: project-id, milestone-index: milestone-index }
                        (merge ms {
                          status:      MILESTONE-PAID,
                          approved-at: stacks-block-height,
                          approver:    (some CONTRACT-OWNER)
                        }))
                      (ok net-payout))
              ERR-NOT-FOUND
            ))
      ERR-NOT-FOUND
    )
  )
)

;; Contract owner rejects a submitted milestone (returns it to pending)
(define-public (reject-milestone
    (project-id      uint)
    (milestone-index uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? milestones { project-id: project-id, milestone-index: milestone-index })
      ms (begin
            (asserts! (is-eq (get status ms) MILESTONE-SUBMITTED) ERR-MILESTONE-NOT-READY)
            (map-set milestones
              { project-id: project-id, milestone-index: milestone-index }
              (merge ms {
                status:      MILESTONE-REJECTED,
                approved-at: stacks-block-height,
                approver:    (some CONTRACT-OWNER)
              }))
            (ok true))
      ERR-NOT-FOUND
    )
  )
)

(define-read-only (get-milestone (project-id uint) (milestone-index uint))
  (map-get? milestones { project-id: project-id, milestone-index: milestone-index })
)

;; ============================================================
;; INVESTMENT ENGINE
;; ============================================================

;; Invest STX into an active project
(define-public (invest (project-id uint) (amount uint))
  (begin
    (asserts! (>= amount MIN-INVESTMENT) ERR-INVALID-PARAMS)
    (match (map-get? projects { project-id: project-id })
      proj (begin
              (asserts! (is-eq (get status proj) STATUS-ACTIVE) ERR-PROJECT-INACTIVE)
              (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
              (match (map-get? investments { project-id: project-id, investor: tx-sender })
                existing-inv
                  (map-set investments
                    { project-id: project-id, investor: tx-sender }
                    (merge existing-inv {
                      amount: (+ (get amount existing-inv) amount)
                    }))
                (begin
                  (map-set investments
                    { project-id: project-id, investor: tx-sender }
                    {
                      amount:      amount,
                      invested-at: stacks-block-height,
                      claimed:     false
                    }
                  )
                  (let ((prev-count
                          (default-to u0
                            (get count
                              (map-get? project-investor-count
                                { project-id: project-id })))))
                    (map-set project-investor-count
                      { project-id: project-id }
                      { count: (+ prev-count u1) })
                  )
                )
              )
              (map-set projects
                { project-id: project-id }
                (merge proj {
                  funded-amount: (+ (get funded-amount proj) amount),
                  updated-at:    stacks-block-height
                }))
              (ok amount))
      ERR-NOT-FOUND
    )
  )
)

;; Investors reclaim funds when a project is cancelled
(define-public (claim-refund (project-id uint))
  (begin
    (asserts! (is-eq (get-project-status project-id) STATUS-CANCELLED)
              ERR-PROJECT-INACTIVE)
    (match (map-get? investments { project-id: project-id, investor: tx-sender })
      inv (begin
            (asserts! (not (get claimed inv)) ERR-ALREADY-EXISTS)
            (let ((refund-amount (get amount inv)))
              (asserts! (> refund-amount u0) ERR-INSUFFICIENT-FUNDS)
              (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
              (map-set investments
                { project-id: project-id, investor: tx-sender }
                (merge inv { claimed: true }))
              (ok refund-amount)
            ))
      ERR-NOT-FOUND
    )
  )
)

(define-read-only (get-investment (project-id uint) (investor principal))
  (map-get? investments { project-id: project-id, investor: investor })
)

(define-read-only (get-investor-count (project-id uint))
  (default-to u0
    (get count (map-get? project-investor-count { project-id: project-id })))
)

(define-read-only (is-funded (project-id uint))
  (match (map-get? projects { project-id: project-id })
    proj (>= (get funded-amount proj) (get funding-goal proj))
    false
  )
)

;; ============================================================
;; SUPPLY CHAIN TRACKING
;; ============================================================

;; Register a new supply-chain batch (active operator or project owner)
(define-public (create-batch
    (project-id   uint)
    (origin       (string-ascii 80))
    (product-type (string-ascii 80))
    (quantity     uint)
    (unit         (string-ascii 16)))
  (begin
    (asserts!
      (or (is-active-operator tx-sender)
          (is-project-owner project-id tx-sender))
      ERR-UNAUTHORIZED)
    (asserts! (project-exists project-id) ERR-NOT-FOUND)
    (asserts! (> quantity u0)             ERR-INVALID-PARAMS)
    (asserts! (> (len origin) u0)         ERR-INVALID-PARAMS)
    (asserts! (> (len product-type) u0)   ERR-INVALID-PARAMS)
    (let ((batch-id (var-get next-batch-id)))
      (map-set supply-batches
        { batch-id: batch-id }
        {
          project-id:   project-id,
          origin:       origin,
          product-type: product-type,
          quantity:     quantity,
          unit:         unit,
          status:       BATCH-CREATED,
          created-by:   tx-sender,
          created-at:   stacks-block-height,
          updated-at:   stacks-block-height
        }
      )
      (map-set batch-custody-step { batch-id: batch-id } { current-step: u0 })
      (var-set next-batch-id (+ batch-id u1))
      (var-set total-batches (+ (var-get total-batches) u1))
      (ok batch-id)
    )
  )
)

;; Active operators log a custody handoff in the supply chain
(define-public (log-custody
    (batch-id   uint)
    (location   (string-ascii 80))
    (note       (string-ascii 128))
    (new-status uint))
  (begin
    (asserts! (is-active-operator tx-sender) ERR-UNAUTHORIZED)
    (asserts!
      (or
        (is-eq new-status BATCH-IN-TRANSIT)
        (or
          (is-eq new-status BATCH-RECEIVED)
          (is-eq new-status BATCH-VERIFIED)
        )
      )
      ERR-INVALID-PARAMS)
    (match (map-get? supply-batches { batch-id: batch-id })
      batch (begin
               (asserts! (not (is-eq (get status batch) BATCH-RECALLED)) ERR-INVALID-PARAMS)
               (let ((current-step
                       (default-to u0
                         (get current-step
                           (map-get? batch-custody-step { batch-id: batch-id })))))
                 (map-set batch-custody
                   { batch-id: batch-id, step: current-step }
                   {
                     handler:   tx-sender,
                     location:  location,
                     note:      note,
                     timestamp: stacks-block-height
                   }
                 )
                 (map-set batch-custody-step
                   { batch-id: batch-id }
                   { current-step: (+ current-step u1) }
                 )
                 (map-set supply-batches
                   { batch-id: batch-id }
                   (merge batch {
                     status:     new-status,
                     updated-at: stacks-block-height
                   }))
                 (ok current-step)
               ))
      ERR-BATCH-NOT-FOUND
    )
  )
)

;; Operators or contract owner can issue a product recall
(define-public (recall-batch (batch-id uint) (reason (string-ascii 128)))
  (begin
    (asserts!
      (or (is-owner) (is-active-operator tx-sender))
      ERR-UNAUTHORIZED)
    (match (map-get? supply-batches { batch-id: batch-id })
      batch (begin
               (asserts! (not (is-eq (get status batch) BATCH-RECALLED)) ERR-INVALID-PARAMS)
               (let ((current-step
                       (default-to u0
                         (get current-step
                           (map-get? batch-custody-step { batch-id: batch-id })))))
                 (map-set batch-custody
                   { batch-id: batch-id, step: current-step }
                   {
                     handler:   tx-sender,
                     location:  "RECALL",
                     note:      reason,
                     timestamp: stacks-block-height
                   }
                 )
                 (map-set batch-custody-step
                   { batch-id: batch-id }
                   { current-step: (+ current-step u1) }
                 )
                 (map-set supply-batches
                   { batch-id: batch-id }
                   (merge batch {
                     status:     BATCH-RECALLED,
                     updated-at: stacks-block-height
                   }))
                 (ok true)
               ))
      ERR-BATCH-NOT-FOUND
    )
  )
)

(define-read-only (get-batch (batch-id uint))
  (map-get? supply-batches { batch-id: batch-id })
)

(define-read-only (get-custody-log (batch-id uint) (step uint))
  (map-get? batch-custody { batch-id: batch-id, step: step })
)

(define-read-only (get-batch-step (batch-id uint))
  (default-to u0
    (get current-step (map-get? batch-custody-step { batch-id: batch-id })))
)

(define-read-only (get-total-batches)
  (var-get total-batches)
)

;; ============================================================
;; GOVERNANCE
;; ============================================================

;; Active operators can submit governance proposals
(define-public (create-proposal
    (title       (string-ascii 80))
    (description (string-ascii 256)))
  (begin
    (asserts! (is-active-operator tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> (len title) u0)             ERR-INVALID-PARAMS)
    (let ((proposal-id (var-get next-proposal-id)))
      (map-set proposals
        { proposal-id: proposal-id }
        {
          proposer:    tx-sender,
          title:       title,
          description: description,
          vote-yes:    u0,
          vote-no:     u0,
          vote-end:    (+ stacks-block-height VOTE-PERIOD-BLOCKS),
          executed:    false,
          passed:      false
        }
      )
      (var-set next-proposal-id (+ proposal-id u1))
      (ok proposal-id)
    )
  )
)

;; Active operators cast one vote per proposal during the voting window
(define-public (cast-vote (proposal-id uint) (in-favor bool))
  (begin
    (asserts! (is-active-operator tx-sender) ERR-UNAUTHORIZED)
    (asserts!
      (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
      ERR-ALREADY-VOTED)
    (match (map-get? proposals { proposal-id: proposal-id })
      proposal (begin
                  (asserts!
                    (<= stacks-block-height (get vote-end proposal))
                    ERR-VOTE-CLOSED)
                  (let ((weight u1))
                    (map-set votes
                      { proposal-id: proposal-id, voter: tx-sender }
                      { in-favor: in-favor, weight: weight }
                    )
                    (map-set proposals
                      { proposal-id: proposal-id }
                      (merge proposal {
                        vote-yes: (if in-favor
                                    (+ (get vote-yes proposal) weight)
                                    (get vote-yes proposal)),
                        vote-no:  (if in-favor
                                    (get vote-no proposal)
                                    (+ (get vote-no proposal) weight))
                      }))
                    (ok weight)
                  ))
      ERR-NOT-FOUND
    )
  )
)

;; Contract owner finalizes a proposal after its voting period ends
(define-public (finalize-proposal (proposal-id uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (match (map-get? proposals { proposal-id: proposal-id })
      proposal (begin
                  (asserts! (not (get executed proposal)) ERR-ALREADY-EXISTS)
                  (asserts!
                    (> stacks-block-height (get vote-end proposal))
                    ERR-VOTE-CLOSED)
                  (let ((passed (> (get vote-yes proposal) (get vote-no proposal))))
                    (map-set proposals
                      { proposal-id: proposal-id }
                      (merge proposal {
                        executed: true,
                        passed:   passed
                      }))
                    (ok passed)
                  ))
      ERR-NOT-FOUND
    )
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (proposal-is-open (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal (<= stacks-block-height (get vote-end proposal))
    false
  )
)

;; ============================================================
;; TREASURY
;; ============================================================

;; Contract owner withdraws accumulated platform fees to themselves
(define-public (withdraw-treasury (amount uint))
  (begin
    (asserts! (is-owner) ERR-NOT-OWNER)
    (asserts! (<= amount (var-get treasury-balance)) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (ok amount)
  )
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

;; ============================================================
;; PLATFORM STATISTICS
;; ============================================================

(define-read-only (get-platform-stats)
  {
    total-projects:   (var-get total-projects),
    total-batches:    (var-get total-batches),
    next-project-id:  (var-get next-project-id),
    next-batch-id:    (var-get next-batch-id),
    next-proposal-id: (var-get next-proposal-id),
    treasury-balance: (var-get treasury-balance),
    current-block:    stacks-block-height
  }
)
