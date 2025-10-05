(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_NOT_FOUND (err u401))
(define-constant ERR_INVALID_SCORE (err u402))

(define-constant DECAY_RATE_PER_BLOCK u1)
(define-constant ACTIVITY_BOOST u500)
(define-constant MAX_REPUTATION u10000)
(define-constant MIN_REPUTATION u1000)
(define-constant DECAY_THRESHOLD_BLOCKS u4320)
(define-constant BOOST_WINDOW_BLOCKS u2160)

(define-map reputation-scores
  { worker: principal }
  {
    base-score: uint,
    current-multiplier: uint,
    last-activity: uint,
    total-boosts: uint,
    decay-applied: uint
  }
)

(define-map activity-streaks
  { worker: principal }
  {
    current-streak: uint,
    longest-streak: uint,
    last-streak-update: uint
  }
)

(define-data-var total-reputation-pool uint u0)

(define-public (initialize-reputation (worker principal) (initial-score uint))
  (begin
    (asserts! (and (>= initial-score MIN_REPUTATION) (<= initial-score MAX_REPUTATION)) ERR_INVALID_SCORE)
    (asserts! (is-none (map-get? reputation-scores { worker: worker })) ERR_UNAUTHORIZED)
    
    (map-set reputation-scores
      { worker: worker }
      {
        base-score: initial-score,
        current-multiplier: u100,
        last-activity: stacks-block-height,
        total-boosts: u0,
        decay-applied: u0
      }
    )
    
    (map-set activity-streaks
      { worker: worker }
      {
        current-streak: u0,
        longest-streak: u0,
        last-streak-update: stacks-block-height
      }
    )
    
    (var-set total-reputation-pool (+ (var-get total-reputation-pool) initial-score))
    (ok true)
  )
)

(define-public (record-activity (worker principal))
  (let (
    (rep-data (unwrap! (map-get? reputation-scores { worker: worker }) ERR_NOT_FOUND))
    (blocks-since-activity (- stacks-block-height (get last-activity rep-data)))
  )
    (let (
      (calculated-decay (calculate-decay blocks-since-activity (get base-score rep-data)))
      (new-base (if (> (get base-score rep-data) calculated-decay)
                   (- (get base-score rep-data) calculated-decay)
                   MIN_REPUTATION))
      (activity-boost (if (<= blocks-since-activity BOOST_WINDOW_BLOCKS) ACTIVITY_BOOST u0))
      (final-score (+ new-base activity-boost))
    )
      (map-set reputation-scores
        { worker: worker }
        {
          base-score: final-score,
          current-multiplier: (calculate-multiplier blocks-since-activity),
          last-activity: stacks-block-height,
          total-boosts: (+ (get total-boosts rep-data) (if (> activity-boost u0) u1 u0)),
          decay-applied: (+ (get decay-applied rep-data) calculated-decay)
        }
      )
      
      (update-streak worker blocks-since-activity)
      (ok true)
    )
  )
)

(define-private (calculate-decay (blocks-elapsed uint) (base-score uint))
  (let ((decay-amount (if (> blocks-elapsed DECAY_THRESHOLD_BLOCKS)
                         (* (- blocks-elapsed DECAY_THRESHOLD_BLOCKS) DECAY_RATE_PER_BLOCK)
                         u0)))
    (if (> decay-amount (/ base-score u2))
      (/ base-score u2)
      decay-amount)
  )
)

(define-private (calculate-multiplier (blocks-elapsed uint))
  (if (<= blocks-elapsed BOOST_WINDOW_BLOCKS)
    u120
    (if (<= blocks-elapsed DECAY_THRESHOLD_BLOCKS)
      u100
      (if (> blocks-elapsed (* DECAY_THRESHOLD_BLOCKS u3))
        u70
        u85)
    )
  )
)

(define-private (update-streak (worker principal) (blocks-elapsed uint))
  (match (map-get? activity-streaks { worker: worker })
    streak-data
    (let (
      (new-streak (if (<= blocks-elapsed BOOST_WINDOW_BLOCKS)
                     (+ (get current-streak streak-data) u1)
                     u0))
      (new-longest (if (> new-streak (get longest-streak streak-data))
                      new-streak
                      (get longest-streak streak-data)))
    )
      (map-set activity-streaks
        { worker: worker }
        {
          current-streak: new-streak,
          longest-streak: new-longest,
          last-streak-update: stacks-block-height
        }
      )
    )
    false
  )
)

(define-read-only (get-reputation-score (worker principal))
  (map-get? reputation-scores { worker: worker })
)

(define-read-only (get-activity-streak (worker principal))
  (map-get? activity-streaks { worker: worker })
)

(define-read-only (get-effective-reputation (worker principal))
  (match (map-get? reputation-scores { worker: worker })
    rep-data
    (some (/ (* (get base-score rep-data) (get current-multiplier rep-data)) u100))
    none
  )
)

(define-read-only (is-worker-active (worker principal))
  (match (map-get? reputation-scores { worker: worker })
    rep-data
    (<= (- stacks-block-height (get last-activity rep-data)) DECAY_THRESHOLD_BLOCKS)
    false
  )
)

(define-read-only (get-total-reputation-pool)
  (var-get total-reputation-pool)
)
