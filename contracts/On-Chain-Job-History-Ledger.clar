(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_RATING (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INVALID_DURATION (err u104))
(define-constant ERR_INVALID_SALARY (err u105))

(define-map user-profiles
  { user: principal }
  {
    total-jobs: uint,
    average-rating: uint,
    total-earnings: uint,
    verified: bool,
    created-at: uint
  }
)

(define-map job-records
  { job-id: uint }
  {
    worker: principal,
    employer: principal,
    title: (string-ascii 100),
    platform: (string-ascii 50),
    start-date: uint,
    end-date: uint,
    salary: uint,
    rating: uint,
    skills: (list 10 (string-ascii 30)),
    verified: bool,
    created-at: uint
  }
)

(define-map employer-profiles
  { employer: principal }
  {
    company-name: (string-ascii 100),
    total-jobs-posted: uint,
    average-rating-given: uint,
    verified: bool,
    created-at: uint
  }
)

(define-map job-verifications
  { job-id: uint }
  {
    verifier: principal,
    verified-at: uint,
    verification-type: (string-ascii 20)
  }
)

(define-map platform-stats
  { platform: (string-ascii 50) }
  {
    total-jobs: uint,
    total-workers: uint,
    average-rating: uint
  }
)

(define-data-var next-job-id uint u1)
(define-data-var total-users uint u0)
(define-data-var total-employers uint u0)

(define-public (create-user-profile)
  (let ((user tx-sender))
    (asserts! (is-none (map-get? user-profiles { user: user })) ERR_ALREADY_EXISTS)
    (map-set user-profiles
      { user: user }
      {
        total-jobs: u0,
        average-rating: u0,
        total-earnings: u0,
        verified: false,
        created-at: stacks-block-height
      }
    )
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

(define-public (create-employer-profile (company-name (string-ascii 100)))
  (let ((employer tx-sender))
    (asserts! (is-none (map-get? employer-profiles { employer: employer })) ERR_ALREADY_EXISTS)
    (map-set employer-profiles
      { employer: employer }
      {
        company-name: company-name,
        total-jobs-posted: u0,
        average-rating-given: u0,
        verified: false,
        created-at: stacks-block-height
      }
    )
    (var-set total-employers (+ (var-get total-employers) u1))
    (ok true)
  )
)

(define-public (add-job-record 
  (worker principal)
  (title (string-ascii 100))
  (platform (string-ascii 50))
  (start-date uint)
  (end-date uint)
  (salary uint)
  (rating uint)
  (skills (list 10 (string-ascii 30)))
)
  (let (
    (job-id (var-get next-job-id))
    (employer tx-sender)
  )
    (asserts! (> rating u0) ERR_INVALID_RATING)
    (asserts! (<= rating u5) ERR_INVALID_RATING)
    (asserts! (> end-date start-date) ERR_INVALID_DURATION)
    (asserts! (> salary u0) ERR_INVALID_SALARY)
    
    (map-set job-records
      { job-id: job-id }
      {
        worker: worker,
        employer: employer,
        title: title,
        platform: platform,
        start-date: start-date,
        end-date: end-date,
        salary: salary,
        rating: rating,
        skills: skills,
        verified: false,
        created-at: stacks-block-height
      }
    )
    
    (update-user-stats worker salary rating)
    (update-employer-stats employer rating)
    (update-platform-stats platform)
    (unwrap-panic (check-and-award-badges worker job-id))
    (var-set next-job-id (+ job-id u1))
    (ok job-id)
  )
)

(define-private (update-user-stats (user principal) (salary uint) (rating uint))
  (match (map-get? user-profiles { user: user })
    profile
    (let (
      (new-total-jobs (+ (get total-jobs profile) u1))
      (new-total-earnings (+ (get total-earnings profile) salary))
      (current-avg (get average-rating profile))
      (new-avg (if (is-eq current-avg u0)
                  rating
                  (/ (+ (* current-avg (get total-jobs profile)) rating) new-total-jobs)))
    )
      (map-set user-profiles
        { user: user }
        (merge profile {
          total-jobs: new-total-jobs,
          average-rating: new-avg,
          total-earnings: new-total-earnings
        })
      )
    )
    false
  )
)

(define-private (update-employer-stats (employer principal) (rating uint))
  (match (map-get? employer-profiles { employer: employer })
    profile
    (let (
      (new-total-jobs (+ (get total-jobs-posted profile) u1))
      (current-avg (get average-rating-given profile))
      (new-avg (if (is-eq current-avg u0)
                  rating
                  (/ (+ (* current-avg (get total-jobs-posted profile)) rating) new-total-jobs)))
    )
      (map-set employer-profiles
        { employer: employer }
        (merge profile {
          total-jobs-posted: new-total-jobs,
          average-rating-given: new-avg
        })
      )
    )
    false
  )
)

(define-private (update-platform-stats (platform (string-ascii 50)))
  (match (map-get? platform-stats { platform: platform })
    stats
    (map-set platform-stats
      { platform: platform }
      (merge stats {
        total-jobs: (+ (get total-jobs stats) u1)
      })
    )
    (map-set platform-stats
      { platform: platform }
      {
        total-jobs: u1,
        total-workers: u1,
        average-rating: u0
      }
    )
  )
)

(define-public (verify-job-record (job-id uint) (verification-type (string-ascii 20)))
  (let ((verifier tx-sender))
    (asserts! (is-some (map-get? job-records { job-id: job-id })) ERR_NOT_FOUND)
    
    (map-set job-verifications
      { job-id: job-id }
      {
        verifier: verifier,
        verified-at: stacks-block-height,
        verification-type: verification-type
      }
    )
    
    (match (map-get? job-records { job-id: job-id })
      job-record
      (map-set job-records
        { job-id: job-id }
        (merge job-record { verified: true })
      )
      false
    )
    (ok true)
  )
)

(define-public (verify-user (user principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? user-profiles { user: user })
      profile
      (begin
        (map-set user-profiles
          { user: user }
          (merge profile { verified: true })
        )
        (ok true)
      )
      ERR_NOT_FOUND
    )
  )
)

(define-public (verify-employer (employer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? employer-profiles { employer: employer })
      profile
      (begin
        (map-set employer-profiles
          { employer: employer }
          (merge profile { verified: true })
        )
        (ok true)
      )
      ERR_NOT_FOUND
    )
  )
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-employer-profile (employer principal))
  (map-get? employer-profiles { employer: employer })
)

(define-read-only (get-job-record (job-id uint))
  (map-get? job-records { job-id: job-id })
)

(define-read-only (get-job-verification (job-id uint))
  (map-get? job-verifications { job-id: job-id })
)

(define-read-only (get-platform-stats (platform (string-ascii 50)))
  (map-get? platform-stats { platform: platform })
)

(define-read-only (get-total-users)
  (var-get total-users)
)

(define-read-only (get-total-employers)
  (var-get total-employers)
)

(define-read-only (get-next-job-id)
  (var-get next-job-id)
)

(define-read-only (is-user-verified (user principal))
  (match (map-get? user-profiles { user: user })
    profile (get verified profile)
    false
  )
)

(define-read-only (is-employer-verified (employer principal))
  (match (map-get? employer-profiles { employer: employer })
    profile (get verified profile)
    false
  )
)

(define-read-only (get-user-job-count (user principal))
  (match (map-get? user-profiles { user: user })
    profile (get total-jobs profile)
    u0
  )
)

(define-read-only (get-user-average-rating (user principal))
  (match (map-get? user-profiles { user: user })
    profile (get average-rating profile)
    u0
  )
)

(define-read-only (get-user-total-earnings (user principal))
  (match (map-get? user-profiles { user: user })
    profile (get total-earnings profile)
    u0
  )
)

(define-map badge-definitions
  { badge-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    requirement-type: (string-ascii 20),
    requirement-value: uint,
    rarity: (string-ascii 10)
  }
)

(define-map user-badges
  { user: principal, badge-id: uint }
  {
    earned-at: uint,
    job-id-earned: uint
  }
)

(define-map badge-stats
  { badge-id: uint }
  {
    total-earned: uint,
    first-earned-by: (optional principal),
    first-earned-at: uint
  }
)

(define-data-var next-badge-id uint u1)

(define-public (initialize-badges)
  (begin
    (unwrap-panic (create-badge "First Job" "Complete your first job" "job-count" u1 "common"))
    (unwrap-panic (create-badge "Skilled Worker" "Complete 10 jobs" "job-count" u10 "uncommon"))
    (unwrap-panic (create-badge "Expert" "Complete 25 jobs" "job-count" u25 "rare"))
    (unwrap-panic (create-badge "Rating Champion" "Maintain 4.5+ rating over 5 jobs" "rating" u45 "rare"))
    (unwrap-panic (create-badge "High Earner" "Earn 100k+ total" "earnings" u100000 "epic"))
    (ok true)
  )
)

(define-private (create-badge (name (string-ascii 50)) (description (string-ascii 200)) 
                            (req-type (string-ascii 20)) (req-value uint) (rarity (string-ascii 10)))
  (let ((badge-id (var-get next-badge-id)))
    (map-set badge-definitions
      { badge-id: badge-id }
      {
        name: name,
        description: description,
        requirement-type: req-type,
        requirement-value: req-value,
        rarity: rarity
      }
    )
    (var-set next-badge-id (+ badge-id u1))
    (ok badge-id)
  )
)

(define-private (check-and-award-badges (user principal) (job-id uint))
  (let ((profile (unwrap-panic (map-get? user-profiles { user: user }))))
    (unwrap-panic (check-badge-eligibility user u1 (get total-jobs profile) job-id))
    (unwrap-panic (check-badge-eligibility user u2 (get total-jobs profile) job-id))
    (unwrap-panic (check-badge-eligibility user u3 (get total-jobs profile) job-id))
    (unwrap-panic (check-badge-eligibility user u4 (get average-rating profile) job-id))
    (unwrap-panic (check-badge-eligibility user u5 (get total-earnings profile) job-id))
    (ok true)
  )
)

(define-private (check-badge-eligibility (user principal) (badge-id uint) (current-value uint) (job-id uint))
  (match (map-get? badge-definitions { badge-id: badge-id })
    badge-def
    (if (and (>= current-value (get requirement-value badge-def))
             (is-none (map-get? user-badges { user: user, badge-id: badge-id })))
      (award-badge user badge-id job-id)
      (ok false)
    )
    (ok false)
  )
)

(define-private (award-badge (user principal) (badge-id uint) (job-id uint))
  (let ((current-stats (default-to { total-earned: u0, first-earned-by: none, first-earned-at: u0 }
                                   (map-get? badge-stats { badge-id: badge-id }))))
    (map-set user-badges
      { user: user, badge-id: badge-id }
      {
        earned-at: stacks-block-height,
        job-id-earned: job-id
      }
    )
    (map-set badge-stats
      { badge-id: badge-id }
      {
        total-earned: (+ (get total-earned current-stats) u1),
        first-earned-by: (if (is-none (get first-earned-by current-stats)) (some user) (get first-earned-by current-stats)),
        first-earned-at: (if (is-eq (get first-earned-at current-stats) u0) stacks-block-height (get first-earned-at current-stats))
      }
    )
    (ok true)
  )
)

(define-read-only (get-user-badges (user principal))
  (list
    (map-get? user-badges { user: user, badge-id: u1 })
    (map-get? user-badges { user: user, badge-id: u2 })
    (map-get? user-badges { user: user, badge-id: u3 })
    (map-get? user-badges { user: user, badge-id: u4 })
    (map-get? user-badges { user: user, badge-id: u5 })
  )
)

(define-read-only (get-badge-definition (badge-id uint))
  (map-get? badge-definitions { badge-id: badge-id })
)

(define-read-only (get-badge-stats (badge-id uint))
  (map-get? badge-stats { badge-id: badge-id })
)

(define-read-only (has-badge (user principal) (badge-id uint))
  (is-some (map-get? user-badges { user: user, badge-id: badge-id }))
)
