(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_NOT_FOUND (err u301))
(define-constant ERR_ALREADY_EXISTS (err u302))
(define-constant ERR_INVALID_RATING (err u303))
(define-constant ERR_INVALID_PROFICIENCY (err u304))

(define-map worker-skills
  { worker: principal, skill: (string-ascii 30) }
  {
    proficiency-level: uint,
    total-ratings: uint,
    average-rating: uint,
    registered-at: uint
  }
)

(define-map skill-ratings
  { worker: principal, skill: (string-ascii 30), rater: principal }
  {
    rating: uint,
    rated-at: uint,
    job-context: (string-ascii 50)
  }
)

(define-map skill-directory
  { skill: (string-ascii 30) }
  {
    total-workers: uint,
    average-proficiency: uint,
    total-ratings-given: uint
  }
)

(define-public (register-skill (skill (string-ascii 30)) (proficiency-level uint))
  (let ((worker tx-sender))
    (asserts! (and (> proficiency-level u0) (<= proficiency-level u10)) ERR_INVALID_PROFICIENCY)
    (asserts! (is-none (map-get? worker-skills { worker: worker, skill: skill })) ERR_ALREADY_EXISTS)
    
    (map-set worker-skills
      { worker: worker, skill: skill }
      {
        proficiency-level: proficiency-level,
        total-ratings: u0,
        average-rating: u0,
        registered-at: stacks-block-height
      }
    )
    
    (update-skill-directory skill proficiency-level true)
    (ok true)
  )
)

(define-public (rate-worker-skill 
  (worker principal) 
  (skill (string-ascii 30)) 
  (rating uint)
  (job-context (string-ascii 50)))
  (let ((rater tx-sender))
    (asserts! (and (> rating u0) (<= rating u5)) ERR_INVALID_RATING)
    (asserts! (is-some (map-get? worker-skills { worker: worker, skill: skill })) ERR_NOT_FOUND)
    
    (map-set skill-ratings
      { worker: worker, skill: skill, rater: rater }
      {
        rating: rating,
        rated-at: stacks-block-height,
        job-context: job-context
      }
    )
    
    (update-worker-skill-rating worker skill rating)
    (ok true)
  )
)

(define-private (update-skill-directory (skill (string-ascii 30)) (proficiency uint) (is-new-worker bool))
  (match (map-get? skill-directory { skill: skill })
    directory
    (let (
      (current-workers (get total-workers directory))
      (new-workers (if is-new-worker (+ current-workers u1) current-workers))
      (current-avg (get average-proficiency directory))
      (new-avg (if is-new-worker 
                  (/ (+ (* current-avg current-workers) proficiency) new-workers)
                  current-avg))
    )
      (map-set skill-directory
        { skill: skill }
        {
          total-workers: new-workers,
          average-proficiency: new-avg,
          total-ratings-given: (get total-ratings-given directory)
        }
      )
    )
    (map-set skill-directory
      { skill: skill }
      {
        total-workers: u1,
        average-proficiency: proficiency,
        total-ratings-given: u0
      }
    )
  )
)

(define-private (update-worker-skill-rating (worker principal) (skill (string-ascii 30)) (new-rating uint))
  (match (map-get? worker-skills { worker: worker, skill: skill })
    skill-data
    (let (
      (current-total (get total-ratings skill-data))
      (current-avg (get average-rating skill-data))
      (new-total (+ current-total u1))
      (new-avg (if (is-eq current-avg u0)
                  new-rating
                  (/ (+ (* current-avg current-total) new-rating) new-total)))
    )
      (map-set worker-skills
        { worker: worker, skill: skill }
        (merge skill-data {
          total-ratings: new-total,
          average-rating: new-avg
        })
      )
      (match (map-get? skill-directory { skill: skill })
        directory
        (map-set skill-directory
          { skill: skill }
          (merge directory {
            total-ratings-given: (+ (get total-ratings-given directory) u1)
          })
        )
        false
      )
    )
    false
  )
)

(define-read-only (get-worker-skill (worker principal) (skill (string-ascii 30)))
  (map-get? worker-skills { worker: worker, skill: skill })
)

(define-read-only (get-skill-rating (worker principal) (skill (string-ascii 30)) (rater principal))
  (map-get? skill-ratings { worker: worker, skill: skill, rater: rater })
)

(define-read-only (get-skill-directory (skill (string-ascii 30)))
  (map-get? skill-directory { skill: skill })
)

(define-read-only (find-skilled-workers (skill (string-ascii 30)) (min-rating uint))
  (get-skill-directory skill)
)
