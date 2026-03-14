;; CreateHouse DAO - Decentralized Artist Residency Funding Platform
;; A blockchain-based system for funding creative retreats through community governance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_VOTED (err u102))
(define-constant ERR_VOTING_CLOSED (err u103))
(define-constant ERR_VOTING_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_PROPOSAL_NOT_APPROVED (err u107))
(define-constant ERR_MILESTONE_NOT_FOUND (err u108))
(define-constant ERR_ALREADY_CLAIMED (err u109))
(define-constant ERR_INVALID_PARAMETERS (err u110))
(define-constant ERR_NOT_PROPOSAL_OWNER (err u111))
(define-constant ERR_QUORUM_NOT_MET (err u112))
(define-constant ERR_INVALID_STATUS (err u113))

;; Voting configuration
(define-constant VOTING_PERIOD u1440) ;; blocks (~10 days)
(define-constant QUORUM_PERCENTAGE u20) ;; 20% of total tokens
(define-constant APPROVAL_THRESHOLD u60) ;; 60% yes votes
(define-constant MIN_PROPOSAL_AMOUNT u1000000) ;; 1 STX minimum
(define-constant MAX_PROPOSAL_AMOUNT u100000000000) ;; 100,000 STX maximum

;; Data Variables
(define-data-var proposal-counter uint u0)
(define-data-var total-governance-tokens uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee

;; Data Maps

;; Residency proposal storage
(define-map residency-proposals
  uint
  {
    artist: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    metadata-uri: (string-ascii 200),
    requested-amount: uint,
    duration-days: uint,
    location: (string-ascii 100),
    total-milestones: uint,
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voters: uint,
    status: (string-ascii 20),
    funded-amount: uint,
    completed-milestones: uint,
    created-at: uint
  }
)

;; Track votes per user per proposal
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint, voted-at: uint }
)

;; Governance token balances
(define-map governance-tokens
  principal
  { balance: uint, reputation: uint, proposals-created: uint, votes-cast: uint }
)

;; Milestone tracking
(define-map residency-milestones
  { proposal-id: uint, milestone-id: uint }
  {
    description: (string-ascii 300),
    amount: uint,
    deadline-block: uint,
    completed: bool,
    proof-uri: (string-ascii 200),
    claimed: bool
  }
)

;; Treasury contributions tracking
(define-map treasury-contributions
  principal
  { total-contributed: uint, last-contribution: uint }
)

;; Artist reputation and history
(define-map artist-profiles
  principal
  {
    total-proposals: uint,
    approved-proposals: uint,
    completed-residencies: uint,
    total-funded: uint,
    reputation-score: uint
  }
)

;; Read-only functions

(define-read-only (get-proposal (proposal-id uint))
  (map-get? residency-proposals proposal-id)
)

(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-governance-balance (account principal))
  (default-to { balance: u0, reputation: u0, proposals-created: u0, votes-cast: u0 }
    (map-get? governance-tokens account))
)

(define-read-only (get-milestone (proposal-id uint) (milestone-id uint))
  (map-get? residency-milestones { proposal-id: proposal-id, milestone-id: milestone-id })
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-total-governance-tokens)
  (var-get total-governance-tokens)
)

(define-read-only (get-proposal-counter)
  (var-get proposal-counter)
)

(define-read-only (get-artist-profile (artist principal))
  (default-to {
    total-proposals: u0,
    approved-proposals: u0,
    completed-residencies: u0,
    total-funded: u0,
    reputation-score: u0
  } (map-get? artist-profiles artist))
)

(define-read-only (calculate-voting-power (account principal))
  (let (
    (token-data (get-governance-balance account))
    (base-power (get balance token-data))
    (reputation (get reputation token-data))
  )
    (+ base-power (/ (* base-power reputation) u100))
  )
)

(define-read-only (is-quorum-met (proposal-id uint))
  (match (map-get? residency-proposals proposal-id)
    proposal
      (let (
        (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
        (required-votes (/ (* (var-get total-governance-tokens) QUORUM_PERCENTAGE) u100))
      )
        (>= total-votes required-votes)
      )
    false
  )
)

(define-read-only (is-proposal-approved (proposal-id uint))
  (match (map-get? residency-proposals proposal-id)
    proposal
      (let (
        (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
        (yes-percentage (if (> total-votes u0)
          (/ (* (get yes-votes proposal) u100) total-votes)
          u0
        ))
      )
        (and
          (is-quorum-met proposal-id)
          (>= yes-percentage APPROVAL_THRESHOLD)
        )
      )
    false
  )
)

;; Public functions

;; Initialize governance tokens for participants
(define-public (mint-governance-tokens (amount uint))
  (let (
    (current-balance (get balance (get-governance-balance tx-sender)))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (map-set governance-tokens
      tx-sender
      {
        balance: (+ current-balance amount),
        reputation: (get reputation (get-governance-balance tx-sender)),
        proposals-created: (get proposals-created (get-governance-balance tx-sender)),
        votes-cast: (get votes-cast (get-governance-balance tx-sender))
      }
    )
    (var-set total-governance-tokens (+ (var-get total-governance-tokens) amount))
    (ok amount)
  )
)

;; Contribute to treasury
(define-public (contribute-to-treasury (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (match (map-get? treasury-contributions tx-sender)
      existing
        (map-set treasury-contributions
          tx-sender
          {
            total-contributed: (+ (get total-contributed existing) amount),
            last-contribution: stacks-block-height
          }
        )
      (map-set treasury-contributions
        tx-sender
        { total-contributed: amount, last-contribution: stacks-block-height }
      )
    )
    (ok amount)
  )
)

;; Submit residency proposal
(define-public (submit-residency-proposal
  (title (string-ascii 100))
  (description (string-ascii 500))
  (metadata-uri (string-ascii 200))
  (requested-amount uint)
  (duration-days uint)
  (location (string-ascii 100))
  (total-milestones uint)
)
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (artist-data (get-artist-profile tx-sender))
    (current-height stacks-block-height)
  )
    (asserts! (>= requested-amount MIN_PROPOSAL_AMOUNT) ERR_INVALID_AMOUNT)
    (asserts! (<= requested-amount MAX_PROPOSAL_AMOUNT) ERR_INVALID_AMOUNT)
    (asserts! (> duration-days u0) ERR_INVALID_PARAMETERS)
    (asserts! (> total-milestones u0) ERR_INVALID_PARAMETERS)
    (asserts! (<= total-milestones u10) ERR_INVALID_PARAMETERS)
    
    (map-set residency-proposals
      proposal-id
      {
        artist: tx-sender,
        title: title,
        description: description,
        metadata-uri: metadata-uri,
        requested-amount: requested-amount,
        duration-days: duration-days,
        location: location,
        total-milestones: total-milestones,
        start-block: current-height,
        end-block: (+ current-height VOTING_PERIOD),
        yes-votes: u0,
        no-votes: u0,
        total-voters: u0,
        status: "voting",
        funded-amount: u0,
        completed-milestones: u0,
        created-at: current-height
      }
    )
    
    (map-set artist-profiles
      tx-sender
      {
        total-proposals: (+ (get total-proposals artist-data) u1),
        approved-proposals: (get approved-proposals artist-data),
        completed-residencies: (get completed-residencies artist-data),
        total-funded: (get total-funded artist-data),
        reputation-score: (get reputation-score artist-data)
      }
    )
    
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

;; Vote on proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-yes bool))
  (let (
    (proposal (unwrap! (map-get? residency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (voter-power (calculate-voting-power tx-sender))
    (voter-data (get-governance-balance tx-sender))
    (current-height stacks-block-height)
  )
    (asserts! (> voter-power u0) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    (asserts! (<= current-height (get end-block proposal)) ERR_VOTING_CLOSED)
    (asserts! (is-eq (get status proposal) "voting") ERR_INVALID_STATUS)
    
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote-yes, weight: voter-power, voted-at: current-height }
    )
    
    (map-set residency-proposals
      proposal-id
      (merge proposal {
        yes-votes: (if vote-yes (+ (get yes-votes proposal) voter-power) (get yes-votes proposal)),
        no-votes: (if vote-yes (get no-votes proposal) (+ (get no-votes proposal) voter-power)),
        total-voters: (+ (get total-voters proposal) u1)
      })
    )
    
    (map-set governance-tokens
      tx-sender
      (merge voter-data {
        votes-cast: (+ (get votes-cast voter-data) u1),
        reputation: (+ (get reputation voter-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Finalize proposal after voting period
(define-public (finalize-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? residency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (artist-data (get-artist-profile (get artist proposal)))
    (current-height stacks-block-height)
  )
    (asserts! (> current-height (get end-block proposal)) ERR_VOTING_ACTIVE)
    (asserts! (is-eq (get status proposal) "voting") ERR_INVALID_STATUS)
    
    (if (is-proposal-approved proposal-id)
      (begin
        (map-set residency-proposals
          proposal-id
          (merge proposal { status: "approved" })
        )
        (map-set artist-profiles
          (get artist proposal)
          (merge artist-data {
            approved-proposals: (+ (get approved-proposals artist-data) u1),
            reputation-score: (+ (get reputation-score artist-data) u10)
          })
        )
        (ok "approved")
      )
      (begin
        (map-set residency-proposals
          proposal-id
          (merge proposal { status: "rejected" })
        )
        (ok "rejected")
      )
    )
  )
)

;; Fund approved proposal
(define-public (fund-residency (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? residency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (requested (get requested-amount proposal))
    (platform-fee (/ (* requested (var-get platform-fee-percentage)) u100))
    (artist-amount (- requested platform-fee))
  )
    (asserts! (is-eq (get status proposal) "approved") ERR_PROPOSAL_NOT_APPROVED)
    (asserts! (>= (var-get treasury-balance) requested) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? artist-amount tx-sender (get artist proposal))))
    (var-set treasury-balance (- (var-get treasury-balance) requested))
    
    (map-set residency-proposals
      proposal-id
      (merge proposal {
        status: "funded",
        funded-amount: artist-amount
      })
    )
    
    (let (
      (artist-data (get-artist-profile (get artist proposal)))
    )
      (map-set artist-profiles
        (get artist proposal)
        (merge artist-data {
          total-funded: (+ (get total-funded artist-data) artist-amount)
        })
      )
    )
    
    (ok artist-amount)
  )
)

;; Create milestone for funded residency
(define-public (create-milestone
  (proposal-id uint)
  (milestone-id uint)
  (description (string-ascii 300))
  (amount uint)
  (deadline-blocks uint)
)
  (let (
    (proposal (unwrap! (map-get? residency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (current-height stacks-block-height)
  )
    (asserts! (is-eq tx-sender (get artist proposal)) ERR_NOT_PROPOSAL_OWNER)
    (asserts! (is-eq (get status proposal) "funded") ERR_INVALID_STATUS)
    (asserts! (<= milestone-id (get total-milestones proposal)) ERR_INVALID_PARAMETERS)
    
    (map-set residency-milestones
      { proposal-id: proposal-id, milestone-id: milestone-id }
      {
        description: description,
        amount: amount,
        deadline-block: (+ current-height deadline-blocks),
        completed: false,
        proof-uri: "",
        claimed: false
      }
    )
    (ok true)
  )
)

;; Submit milestone completion
(define-public (complete-milestone
  (proposal-id uint)
  (milestone-id uint)
  (proof-uri (string-ascii 200))
)
  (let (
    (proposal (unwrap! (map-get? residency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (milestone (unwrap! (map-get? residency-milestones { proposal-id: proposal-id, milestone-id: milestone-id }) ERR_MILESTONE_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get artist proposal)) ERR_NOT_PROPOSAL_OWNER)
    (asserts! (not (get completed milestone)) ERR_ALREADY_CLAIMED)
    
    (map-set residency-milestones
      { proposal-id: proposal-id, milestone-id: milestone-id }
      (merge milestone {
        completed: true,
        proof-uri: proof-uri
      })
    )
    
    (map-set residency-proposals
      proposal-id
      (merge proposal {
        completed-milestones: (+ (get completed-milestones proposal) u1)
      })
    )
    
    (if (is-eq (+ (get completed-milestones proposal) u1) (get total-milestones proposal))
      (begin
        (map-set residency-proposals
          proposal-id
          (merge proposal { status: "completed" })
        )
        (let (
          (artist-data (get-artist-profile (get artist proposal)))
        )
          (map-set artist-profiles
            (get artist proposal)
            (merge artist-data {
              completed-residencies: (+ (get completed-residencies artist-data) u1),
              reputation-score: (+ (get reputation-score artist-data) u50)
            })
          )
        )
        (ok true)
      )
      (ok true)
    )
  )
)

;; Withdraw governance tokens (simulated burn)
(define-public (withdraw-governance-tokens (amount uint))
  (let (
    (current-balance (get balance (get-governance-balance tx-sender)))
    (user-data (get-governance-balance tx-sender))
  )
    (asserts! (>= current-balance amount) ERR_INSUFFICIENT_FUNDS)
    (map-set governance-tokens
      tx-sender
      (merge user-data {
        balance: (- current-balance amount)
      })
    )
    (var-set total-governance-tokens (- (var-get total-governance-tokens) amount))
    (ok amount)
  )
)

;; title: createhouse-dao
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

