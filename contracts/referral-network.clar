(define-constant ERR_UNAUTHORIZED (err u500))
(define-constant ERR_NOT_FOUND (err u501))
(define-constant ERR_ALREADY_REFERRED (err u502))
(define-constant ERR_SELF_REFERRAL (err u503))
(define-constant ERR_REFERRAL_LIMIT (err u504))

(define-constant MAX_REFERRALS_PER_WORKER u25)
(define-constant SUCCESSFUL_JOB_BONUS u100)
(define-constant ENDORSEMENT_WEIGHT u10)

(define-map referrals
  { referrer: principal, referred: principal }
  {
    endorsed-at: uint,
    endorsement-message: (string-ascii 200),
    referral-status: (string-ascii 20),
    successful-jobs: uint,
    bonus-earned: uint
  }
)

(define-map worker-referral-stats
  { worker: principal }
  {
    total-referrals-made: uint,
    successful-referrals: uint,
    total-bonus-earned: uint,
    referral-score: uint,
    referred-by: (optional principal)
  }
)

(define-map endorsement-trust-scores
  { worker: principal }
  {
    endorsements-received: uint,
    endorsements-given: uint,
    trust-level: uint
  }
)

(define-data-var total-referral-network-size uint u0)

(define-public (endorse-worker (referred principal) (message (string-ascii 200)))
  (let (
    (referrer tx-sender)
    (referrer-stats (default-to { total-referrals-made: u0, successful-referrals: u0, 
                                  total-bonus-earned: u0, referral-score: u0, referred-by: none }
                     (map-get? worker-referral-stats { worker: referrer })))
  )
    (asserts! (not (is-eq referrer referred)) ERR_SELF_REFERRAL)
    (asserts! (is-none (map-get? referrals { referrer: referrer, referred: referred })) ERR_ALREADY_REFERRED)
    (asserts! (< (get total-referrals-made referrer-stats) MAX_REFERRALS_PER_WORKER) ERR_REFERRAL_LIMIT)
    
    (map-set referrals
      { referrer: referrer, referred: referred }
      {
        endorsed-at: stacks-block-height,
        endorsement-message: message,
        referral-status: "active",
        successful-jobs: u0,
        bonus-earned: u0
      }
    )
    
    (map-set worker-referral-stats
      { worker: referrer }
      (merge referrer-stats { total-referrals-made: (+ (get total-referrals-made referrer-stats) u1) })
    )
    
    (update-referred-worker-stats referred referrer)
    (update-trust-score referrer true)
    (update-trust-score referred false)
    (var-set total-referral-network-size (+ (var-get total-referral-network-size) u1))
    (ok true)
  )
)

(define-public (record-referral-success (referrer principal) (referred principal))
  (let ((referral-data (unwrap! (map-get? referrals { referrer: referrer, referred: referred }) ERR_NOT_FOUND)))
    (map-set referrals
      { referrer: referrer, referred: referred }
      (merge referral-data {
        successful-jobs: (+ (get successful-jobs referral-data) u1),
        bonus-earned: (+ (get bonus-earned referral-data) SUCCESSFUL_JOB_BONUS)
      })
    )
    
    (match (map-get? worker-referral-stats { worker: referrer })
      stats
      (map-set worker-referral-stats
        { worker: referrer }
        (merge stats {
          successful-referrals: (+ (get successful-referrals stats) u1),
          total-bonus-earned: (+ (get total-bonus-earned stats) SUCCESSFUL_JOB_BONUS),
          referral-score: (+ (get referral-score stats) ENDORSEMENT_WEIGHT)
        })
      )
      false
    )
    (ok true)
  )
)

(define-private (update-referred-worker-stats (referred principal) (referrer principal))
  (match (map-get? worker-referral-stats { worker: referred })
    stats
    (map-set worker-referral-stats
      { worker: referred }
      (merge stats { referred-by: (some referrer) })
    )
    (map-set worker-referral-stats
      { worker: referred }
      { total-referrals-made: u0, successful-referrals: u0, total-bonus-earned: u0,
        referral-score: u0, referred-by: (some referrer) }
    )
  )
)

(define-private (update-trust-score (worker principal) (is-endorser bool))
  (let ((trust-data (default-to { endorsements-received: u0, endorsements-given: u0, trust-level: u0 }
                     (map-get? endorsement-trust-scores { worker: worker }))))
    (map-set endorsement-trust-scores
      { worker: worker }
      {
        endorsements-received: (if is-endorser (get endorsements-received trust-data) 
                                  (+ (get endorsements-received trust-data) u1)),
        endorsements-given: (if is-endorser (+ (get endorsements-given trust-data) u1)
                               (get endorsements-given trust-data)),
        trust-level: (calculate-trust-level 
                       (if is-endorser (get endorsements-given trust-data) (get endorsements-received trust-data))
                       (if is-endorser true false))
      }
    )
  )
)

(define-private (calculate-trust-level (endorsement-count uint) (is-given bool))
  (let ((base-score (* endorsement-count (if is-given u5 u10))))
    (if (> base-score u1000) u1000 base-score)
  )
)

(define-read-only (get-referral (referrer principal) (referred principal))
  (map-get? referrals { referrer: referrer, referred: referred })
)

(define-read-only (get-worker-referral-stats (worker principal))
  (map-get? worker-referral-stats { worker: worker })
)

(define-read-only (get-trust-score (worker principal))
  (map-get? endorsement-trust-scores { worker: worker })
)

(define-read-only (get-network-size)
  (var-get total-referral-network-size)
)

(define-read-only (is-endorsed-by (referrer principal) (referred principal))
  (is-some (map-get? referrals { referrer: referrer, referred: referred }))
)
