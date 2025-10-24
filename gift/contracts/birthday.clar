;; Birthday Gift Pool Smart Contract
;; Allows users to create gift pools for birthdays and contribute to them

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-pool-closed (err u105))
(define-constant err-pool-active (err u106))
(define-constant err-no-contributions (err u107))
(define-constant err-already-claimed (err u108))
(define-constant err-not-birthday (err u109))

;; Data Variables
(define-data-var pool-nonce uint u0)

;; Data Maps
(define-map gift-pools
  uint
  {
    recipient: principal,
    creator: principal,
    birthday: uint,
    target-amount: uint,
    total-contributed: uint,
    is-active: bool,
    claimed: bool,
    created-at: uint
  }
)

(define-map contributions
  {pool-id: uint, contributor: principal}
  {amount: uint, timestamp: uint}
)

(define-map user-pools principal (list 100 uint))
(define-map contributor-pools principal (list 100 uint))

;; Private Functions
(define-private (add-to-user-pools (user principal) (pool-id uint))
  (let ((current-pools (default-to (list) (map-get? user-pools user))))
    (map-set user-pools user (unwrap-panic (as-max-len? (append current-pools pool-id) u100)))
  )
)

(define-private (add-to-contributor-pools (contributor principal) (pool-id uint))
  (let ((current-pools (default-to (list) (map-get? contributor-pools contributor))))
    (map-set contributor-pools contributor 
      (unwrap-panic (as-max-len? (append current-pools pool-id) u100)))
  )
)

;; Read-Only Functions
(define-read-only (get-pool (pool-id uint))
  (ok (map-get? gift-pools pool-id))
)

(define-read-only (get-contribution (pool-id uint) (contributor principal))
  (ok (map-get? contributions {pool-id: pool-id, contributor: contributor}))
)

(define-read-only (get-user-pools (user principal))
  (ok (default-to (list) (map-get? user-pools user)))
)

(define-read-only (get-contributor-pools (contributor principal))
  (ok (default-to (list) (map-get? contributor-pools contributor)))
)

(define-read-only (get-pool-nonce)
  (ok (var-get pool-nonce))
)

(define-read-only (is-birthday-today (birthday uint))
  (let ((current-time block-height))
    (ok (is-eq (mod current-time u52560) (mod birthday u52560)))
  )
)

;; Public Functions
(define-public (create-pool (recipient principal) (birthday uint) (target-amount uint))
  (let
    (
      (new-pool-id (+ (var-get pool-nonce) u1))
    )
    (asserts! (> target-amount u0) err-invalid-amount)
    (asserts! (> birthday block-height) err-invalid-amount)
    
    (map-set gift-pools new-pool-id
      {
        recipient: recipient,
        creator: tx-sender,
        birthday: birthday,
        target-amount: target-amount,
        total-contributed: u0,
        is-active: true,
        claimed: false,
        created-at: block-height
      }
    )
    
    (add-to-user-pools recipient new-pool-id)
    (var-set pool-nonce new-pool-id)
    (ok new-pool-id)
  )
)

(define-public (contribute (pool-id uint) (amount uint))
  (let
    (
      (pool (unwrap! (map-get? gift-pools pool-id) err-not-found))
      (existing-contribution (default-to {amount: u0, timestamp: u0} 
        (map-get? contributions {pool-id: pool-id, contributor: tx-sender})))
    )
    (asserts! (get is-active pool) err-pool-closed)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set contributions
      {pool-id: pool-id, contributor: tx-sender}
      {
        amount: (+ (get amount existing-contribution) amount),
        timestamp: block-height
      }
    )
    
    (map-set gift-pools pool-id
      (merge pool {total-contributed: (+ (get total-contributed pool) amount)})
    )
    
    (if (is-eq (get amount existing-contribution) u0)
      (add-to-contributor-pools tx-sender pool-id)
      true
    )
    
    (ok true)
  )
)

(define-public (claim-gift (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? gift-pools pool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get recipient pool)) err-unauthorized)
    (asserts! (not (get claimed pool)) err-already-claimed)
    (asserts! (>= block-height (get birthday pool)) err-not-birthday)
    (asserts! (> (get total-contributed pool) u0) err-no-contributions)
    
    (try! (as-contract (stx-transfer? (get total-contributed pool) tx-sender (get recipient pool))))
    
    (map-set gift-pools pool-id
      (merge pool {claimed: true, is-active: false})
    )
    
    (ok (get total-contributed pool))
  )
)

(define-public (close-pool (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? gift-pools pool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator pool)) err-unauthorized)
    (asserts! (get is-active pool) err-pool-closed)
    
    (map-set gift-pools pool-id
      (merge pool {is-active: false})
    )
    
    (ok true)
  )
)

(define-public (refund-contribution (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? gift-pools pool-id) err-not-found))
      (contribution (unwrap! (map-get? contributions 
        {pool-id: pool-id, contributor: tx-sender}) err-not-found))
      (refund-amount (get amount contribution))
    )
    (asserts! (not (get is-active pool)) err-pool-active)
    (asserts! (not (get claimed pool)) err-already-claimed)
    (asserts! (> refund-amount u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
    
    (map-delete contributions {pool-id: pool-id, contributor: tx-sender})
    
    (map-set gift-pools pool-id
      (merge pool {total-contributed: (- (get total-contributed pool) refund-amount)})
    )
    
    (ok refund-amount)
  )
)

(define-public (emergency-withdraw (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? gift-pools pool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (get total-contributed pool) u0) err-no-contributions)
    
    (try! (as-contract (stx-transfer? 
      (get total-contributed pool) tx-sender contract-owner)))
    
    (map-set gift-pools pool-id
      (merge pool {total-contributed: u0, is-active: false})
    )
    
    (ok true)
  )
)

(define-public (update-pool-status (pool-id uint) (active bool))
  (let
    (
      (pool (unwrap! (map-get? gift-pools pool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator pool)) err-unauthorized)
    
    (map-set gift-pools pool-id (merge pool {is-active: active}))
    (ok true)
  )
)