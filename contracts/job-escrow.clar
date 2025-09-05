(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_EXISTS (err u202))
(define-constant ERR_INSUFFICIENT_FUNDS (err u203))
(define-constant ERR_INVALID_STATUS (err u204))
(define-constant ERR_ALREADY_RELEASED (err u205))

(define-map escrow-agreements
  { escrow-id: uint }
  {
    employer: principal,
    worker: principal,
    amount: uint,
    job-title: (string-ascii 100),
    deadline: uint,
    status: (string-ascii 20),
    employer-approved: bool,
    worker-confirmed: bool,
    created-at: uint,
    released-at: uint
  }
)

(define-map escrow-balances
  { escrow-id: uint }
  { balance: uint }
)

(define-data-var next-escrow-id uint u1)
(define-data-var total-escrow-value uint u0)

(define-public (create-escrow 
  (worker principal) 
  (amount uint) 
  (job-title (string-ascii 100)) 
  (deadline uint))
  (let (
    (escrow-id (var-get next-escrow-id))
    (employer tx-sender)
  )
    (asserts! (> amount u0) ERR_INSUFFICIENT_FUNDS)
    (asserts! (> deadline stacks-block-height) ERR_INVALID_STATUS)
    
    (try! (stx-transfer? amount employer (as-contract tx-sender)))
    
    (map-set escrow-agreements
      { escrow-id: escrow-id }
      {
        employer: employer,
        worker: worker,
        amount: amount,
        job-title: job-title,
        deadline: deadline,
        status: "active",
        employer-approved: false,
        worker-confirmed: false,
        created-at: stacks-block-height,
        released-at: u0
      }
    )
    
    (map-set escrow-balances
      { escrow-id: escrow-id }
      { balance: amount }
    )
    
    (var-set total-escrow-value (+ (var-get total-escrow-value) amount))
    (var-set next-escrow-id (+ escrow-id u1))
    (ok escrow-id)
  )
)

(define-public (approve-work (escrow-id uint))
  (let ((agreement (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get employer agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) "active") ERR_INVALID_STATUS)
    
    (map-set escrow-agreements
      { escrow-id: escrow-id }
      (merge agreement { employer-approved: true })
    )
    (try! (check-and-release-payment escrow-id))
    (ok true)
  )
)

(define-public (confirm-completion (escrow-id uint))
  (let ((agreement (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get worker agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) "active") ERR_INVALID_STATUS)
    
    (map-set escrow-agreements
      { escrow-id: escrow-id }
      (merge agreement { worker-confirmed: true })
    )
    (try! (check-and-release-payment escrow-id))
    (ok true)
  )
)

(define-private (check-and-release-payment (escrow-id uint))
  (let ((agreement (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND)))
    (if (and (get employer-approved agreement) (get worker-confirmed agreement))
      (release-payment escrow-id)
      (ok false)
    )
  )
)

(define-private (release-payment (escrow-id uint))
  (let (
    (agreement (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND))
    (balance-info (unwrap! (map-get? escrow-balances { escrow-id: escrow-id }) ERR_NOT_FOUND))
  )
    (asserts! (> (get balance balance-info) u0) ERR_ALREADY_RELEASED)
    
    (try! (as-contract (stx-transfer? (get amount agreement) tx-sender (get worker agreement))))
    
    (map-set escrow-agreements
      { escrow-id: escrow-id }
      (merge agreement { 
        status: "completed",
        released-at: stacks-block-height
      })
    )
    
    (map-set escrow-balances
      { escrow-id: escrow-id }
      { balance: u0 }
    )
    
    (var-set total-escrow-value (- (var-get total-escrow-value) (get amount agreement)))
    (ok true)
  )
)

(define-read-only (get-escrow-agreement (escrow-id uint))
  (map-get? escrow-agreements { escrow-id: escrow-id })
)

(define-read-only (get-escrow-balance (escrow-id uint))
  (map-get? escrow-balances { escrow-id: escrow-id })
)

(define-read-only (get-total-escrow-value)
  (var-get total-escrow-value)
)

(define-read-only (is-escrow-ready-for-release (escrow-id uint))
  (match (map-get? escrow-agreements { escrow-id: escrow-id })
    agreement
    (and (get employer-approved agreement) (get worker-confirmed agreement))
    false
  )
)
