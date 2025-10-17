;; Community Talent Assessment & Distribution Protocol
;; This protocol enables decentralized, community-driven talent evaluation where participants can vote on talent across multiple criteria by staking tokens. The system supports three flexible reward distribution models: equal pool distribution among winners, proportional merit-based sharing, and performance-multiplier calculations. Evaluators create assessments with custom criteria and expiration periods, contributors vote by staking tokens on specific criteria, and the protocol automatically handles reward calculations and distributions based on the chosen model once rankings are finalized.

(define-constant contract-administrator tx-sender)
(define-constant min-contribution-threshold u1)
(define-constant max-criteria-allowed u10)
(define-constant max-ranking-positions u5)

(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-ASSESSMENT-EXISTS (err u101))
(define-constant ERR-ASSESSMENT-NOT-FOUND (err u102))
(define-constant ERR-ASSESSMENT-CLOSED (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-ASSESSMENT-FINALIZED (err u105))
(define-constant ERR-CANNOT-CLOSE-ACTIVE (err u106))
(define-constant ERR-CANNOT-CANCEL-EXPIRED (err u107))
(define-constant ERR-INVALID-CRITERIA-LENGTH (err u108))
(define-constant ERR-INVALID-EXPIRATION (err u109))
(define-constant ERR-UNSUPPORTED-DISTRIBUTION (err u110))
(define-constant ERR-MULTIPLIERS-REQUIRED (err u111))
(define-constant ERR-CRITERIA-OUT-OF-RANGE (err u112))
(define-constant ERR-VOTING-PERIOD-ENDED (err u113))
(define-constant ERR-NO-RANKINGS-PROVIDED (err u114))
(define-constant ERR-TOO-MANY-RANKINGS (err u115))
(define-constant ERR-INVALID-RANKING-VALUE (err u116))
(define-constant ERR-NOT-RANKED-CONTRIBUTOR (err u117))
(define-constant ERR-TRANSFER-FAILED (err u118))
(define-constant ERR-ALREADY-CLAIMED (err u119))
(define-constant ERR-EMPTY-ASSESSMENT-TITLE (err u120))
(define-constant ERR-CONTRIBUTION-TOO-LOW (err u121))

(define-data-var assessment-id-counter uint u1)
(define-data-var distribution-models (list 10 (string-ascii 25)) 
  (list "achievement-pool" "merit-sharing" "performance-multiplier"))

(define-map assessment-registry
  { assessment-id: uint }
  {
    creator: principal,
    title: (string-ascii 256),
    criteria-list: (list 10 (string-ascii 64)),
    total-pool: uint,
    accepting-votes: bool,
    final-rankings: (list 5 uint),
    expiration-height: uint,
    distribution-model: (string-ascii 25),
    multiplier-config: (optional (list 10 uint))
  }
)

(define-map participant-votes
  { assessment-id: uint, participant: principal }
  { criteria-choice: uint, staked-amount: uint }
)

(define-read-only (get-assessment-details (assessment-id uint))
  (map-get? assessment-registry { assessment-id: assessment-id })
)

(define-read-only (get-participant-vote (assessment-id uint) (participant principal))
  (map-get? participant-votes { assessment-id: assessment-id, participant: participant })
)

(define-read-only (get-current-block-height)
  block-height
)

(define-read-only (get-next-assessment-id)
  (var-get assessment-id-counter)
)

(define-read-only (get-supported-distribution-models)
  (var-get distribution-models)
)

(define-read-only (estimate-reward-amount 
  (assessment-id uint) 
  (participant principal))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) (err "Assessment does not exist")))
      (vote-data (unwrap! (get-participant-vote assessment-id participant) (err "No vote record found")))
      (rankings (get final-rankings assessment-data))
    )
    (if (> (len rankings) u0)
      (ok (calculate-participant-reward assessment-data vote-data rankings))
      (err "Rankings not yet assigned")
    )
  )
)

(define-private (calculate-participant-reward 
  (assessment-data { creator: principal, title: (string-ascii 256), criteria-list: (list 10 (string-ascii 64)), total-pool: uint, accepting-votes: bool, final-rankings: (list 5 uint), expiration-height: uint, distribution-model: (string-ascii 25), multiplier-config: (optional (list 10 uint)) }) 
  (vote-data { criteria-choice: uint, staked-amount: uint }) 
  (rankings (list 5 uint)))
  (let
    (
      (model-type (get distribution-model assessment-data))
      (pool-total (get total-pool assessment-data))
      (participant-stake (get staked-amount vote-data))
      (winner-count (len rankings))
    )
    (if (is-eq model-type "achievement-pool")
      (/ pool-total winner-count)
      (if (is-eq model-type "merit-sharing")
        participant-stake
        (let
          (
            (multipliers (unwrap! (get multiplier-config assessment-data) u0))
            (criteria-multiplier (unwrap! (element-at multipliers (- (get criteria-choice vote-data) u1)) u0))
          )
          (+ participant-stake (* participant-stake (/ criteria-multiplier u100)))
        )
      )
    )
  )
)

(define-private (get-participant-stake-for-criteria (criteria-idx uint) (assessment-id uint))
  (let
    (
      (vote-data (get-participant-vote assessment-id tx-sender))
    )
    (match vote-data
      data
        (if (is-eq (get criteria-choice data) criteria-idx)
          (get staked-amount data)
          u0
        )
      u0
    )
  )
)

(define-private (refund-participant-stake (assessment-id uint))
  (let
    (
      (vote-data (get-participant-vote assessment-id tx-sender))
      (caller tx-sender)
    )
    (match vote-data
      data 
        (match (as-contract (stx-transfer? (get staked-amount data) tx-sender caller))
          success (begin
            (map-delete participant-votes { assessment-id: assessment-id, participant: caller })
            (ok true)
          )
          error ERR-TRANSFER-FAILED
        )
      ERR-ALREADY-CLAIMED
    )
  )
)

(define-private (are-rankings-valid (rankings (list 5 uint)) (max-criteria uint))
  (let
    (
      (rank-one (element-at rankings u0))
      (rank-two (element-at rankings u1))
      (rank-three (element-at rankings u2))
      (rank-four (element-at rankings u3))
      (rank-five (element-at rankings u4))
    )
    (and
      (match rank-one
        value (and (> value u0) (<= value max-criteria))
        true)
      (match rank-two
        value (and (> value u0) (<= value max-criteria))
        true)
      (match rank-three
        value (and (> value u0) (<= value max-criteria))
        true)
      (match rank-four
        value (and (> value u0) (<= value max-criteria))
        true)
      (match rank-five
        value (and (> value u0) (<= value max-criteria))
        true)
    )
  )
)

(define-private (is-valid-distribution-model (model (string-ascii 25)))
  (is-some (index-of (var-get distribution-models) model))
)

(define-private (does-model-need-multipliers (model (string-ascii 25)))
  (and 
    (not (is-eq model "achievement-pool")) 
    (not (is-eq model "merit-sharing"))
  )
)

(define-private (is-authorized-admin (creator principal))
  (or (is-eq creator tx-sender) (is-eq contract-administrator tx-sender))
)

(define-private (is-criteria-ranked (criteria-idx uint) (rankings (list 5 uint)))
  (is-some (index-of rankings criteria-idx))
)

(define-public (create-assessment 
  (title (string-ascii 256)) 
  (criteria-list (list 10 (string-ascii 64))) 
  (expiration-height uint) 
  (distribution-model (string-ascii 25)) 
  (multiplier-config (optional (list 10 uint))))
  (let
    (
      (new-assessment-id (var-get assessment-id-counter))
    )
    (asserts! (> (len title) u0) ERR-EMPTY-ASSESSMENT-TITLE)
    (asserts! (> (len criteria-list) u1) ERR-INVALID-CRITERIA-LENGTH)
    (asserts! (<= (len criteria-list) max-criteria-allowed) ERR-INVALID-CRITERIA-LENGTH)
    (asserts! (> expiration-height block-height) ERR-INVALID-EXPIRATION)
    (asserts! (is-valid-distribution-model distribution-model) ERR-UNSUPPORTED-DISTRIBUTION)
    (asserts! (or (not (does-model-need-multipliers distribution-model)) (is-some multiplier-config)) ERR-MULTIPLIERS-REQUIRED)
    
    (map-set assessment-registry
      { assessment-id: new-assessment-id }
      {
        creator: tx-sender,
        title: title,
        criteria-list: criteria-list,
        total-pool: u0,
        accepting-votes: true,
        final-rankings: (list),
        expiration-height: expiration-height,
        distribution-model: distribution-model,
        multiplier-config: multiplier-config
      }
    )
    
    (var-set assessment-id-counter (+ new-assessment-id u1))
    (ok new-assessment-id)
  )
)

(define-public (cast-vote (assessment-id uint) (criteria-choice uint) (staked-amount uint))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) ERR-ASSESSMENT-NOT-FOUND))
      (existing-vote (default-to { criteria-choice: u0, staked-amount: u0 } 
                                   (get-participant-vote assessment-id tx-sender)))
    )
    (asserts! (>= staked-amount min-contribution-threshold) ERR-CONTRIBUTION-TOO-LOW)
    (asserts! (get accepting-votes assessment-data) ERR-ASSESSMENT-CLOSED)
    (asserts! (and (> criteria-choice u0) (<= criteria-choice (len (get criteria-list assessment-data)))) ERR-CRITERIA-OUT-OF-RANGE)
    (asserts! (< block-height (get expiration-height assessment-data)) ERR-VOTING-PERIOD-ENDED)
    
    (try! (stx-transfer? staked-amount tx-sender (as-contract tx-sender)))
    
    (map-set participant-votes
      { assessment-id: assessment-id, participant: tx-sender }
      {
        criteria-choice: criteria-choice,
        staked-amount: (+ staked-amount (get staked-amount existing-vote))
      }
    )
    
    (map-set assessment-registry
      { assessment-id: assessment-id }
      (merge assessment-data { total-pool: (+ (get total-pool assessment-data) staked-amount) })
    )
    
    (ok true)
  )
)

(define-public (finalize-assessment (assessment-id uint))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) ERR-ASSESSMENT-NOT-FOUND))
    )
    (asserts! (is-authorized-admin (get creator assessment-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get accepting-votes assessment-data) ERR-ASSESSMENT-CLOSED)
    (asserts! (>= block-height (get expiration-height assessment-data)) ERR-CANNOT-CLOSE-ACTIVE)
    
    (map-set assessment-registry
      { assessment-id: assessment-id }
      (merge assessment-data { accepting-votes: false })
    )
    (ok true)
  )
)

(define-public (cancel-assessment (assessment-id uint))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) ERR-ASSESSMENT-NOT-FOUND))
    )
    (asserts! (is-eq (get creator assessment-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get accepting-votes assessment-data) ERR-ASSESSMENT-CLOSED)
    (asserts! (< block-height (get expiration-height assessment-data)) ERR-CANNOT-CANCEL-EXPIRED)
    
    (map-set assessment-registry
      { assessment-id: assessment-id }
      (merge assessment-data { accepting-votes: false })
    )
    
    (refund-participant-stake assessment-id)
  )
)

(define-public (claim-reward (assessment-id uint))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) ERR-ASSESSMENT-NOT-FOUND))
      (vote-data (unwrap! (get-participant-vote assessment-id tx-sender) ERR-ASSESSMENT-NOT-FOUND))
      (rankings (get final-rankings assessment-data))
      (caller tx-sender)
    )
    (asserts! (is-criteria-ranked (get criteria-choice vote-data) rankings) ERR-NOT-RANKED-CONTRIBUTOR)
    
    (let
      (
        (reward-payout (calculate-participant-reward assessment-data vote-data rankings))
      )
      (try! (as-contract (stx-transfer? reward-payout tx-sender caller)))
      (map-delete participant-votes { assessment-id: assessment-id, participant: caller })
      (ok reward-payout)
    )
  )
)

(define-public (set-rankings (assessment-id uint) (rankings (list 5 uint)))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) ERR-ASSESSMENT-NOT-FOUND))
    )
    (asserts! (is-eq contract-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get accepting-votes assessment-data)) ERR-ASSESSMENT-CLOSED)
    (asserts! (is-eq (len (get final-rankings assessment-data)) u0) ERR-ASSESSMENT-FINALIZED)
    (asserts! (> (len rankings) u0) ERR-NO-RANKINGS-PROVIDED)
    (asserts! (<= (len rankings) max-ranking-positions) ERR-TOO-MANY-RANKINGS)
    
    (asserts! (are-rankings-valid rankings (len (get criteria-list assessment-data))) ERR-INVALID-RANKING-VALUE)
    
    (map-set assessment-registry
      { assessment-id: assessment-id }
      (merge assessment-data { final-rankings: rankings })
    )
    (ok true)
  )
)

(define-public (get-protocol-info)
  (ok {
    protocol-name: "Community Talent Assessment & Distribution Protocol",
    administrator: contract-administrator,
    total-assessments: (- (var-get assessment-id-counter) u1),
    supported-models: (var-get distribution-models)
  })
)

(define-public (get-assessment-stats (assessment-id uint))
  (let
    (
      (assessment-data (unwrap! (get-assessment-details assessment-id) ERR-ASSESSMENT-NOT-FOUND))
    )
    (ok {
      total-pool: (get total-pool assessment-data),
      criteria-count: (len (get criteria-list assessment-data)),
      has-rankings: (> (len (get final-rankings assessment-data)) u0),
      blocks-remaining: (- (get expiration-height assessment-data) block-height)
    })
  )
)

(begin
  (var-set assessment-id-counter u1)
)