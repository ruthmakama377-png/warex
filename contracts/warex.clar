;; WareX - Tokenized Warehouse Management System
;; A decentralized warehouse management contract for tracking storage capacity in real-time

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-capacity (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-expired (err u106))
(define-constant err-invalid-quantity (err u107))
(define-constant err-storage-not-found (err u108))
(define-constant err-item-not-found (err u109))

;; Data Variables
(define-data-var warehouse-nonce uint u0)
(define-data-var storage-nonce uint u0)
(define-data-var item-nonce uint u0)
(define-data-var total-warehouses uint u0)
(define-data-var total-capacity uint u0)
(define-data-var total-occupied uint u0)

;; Data Maps

;; Warehouse data structure
(define-map warehouses
  { warehouse-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    total-capacity: uint,
    occupied-capacity: uint,
    location: (string-ascii 128),
    created-at: uint,
    active: bool
  }
)

;; Storage allocation tracking
(define-map storage-allocations
  { storage-id: uint }
  {
    warehouse-id: uint,
    renter: principal,
    capacity-reserved: uint,
    start-block: uint,
    end-block: uint,
    active: bool,
    price-per-unit: uint
  }
)

;; Item inventory tracking
(define-map inventory-items
  { item-id: uint }
  {
    storage-id: uint,
    warehouse-id: uint,
    item-type: (string-ascii 64),
    quantity: uint,
    stored-at: uint,
    expiry-block: uint,
    owner: principal
  }
)

;; User warehouse relationships
(define-map user-warehouses
  { user: principal, warehouse-id: uint }
  { has-access: bool }
)

;; Storage capacity tokens per user per warehouse
(define-map capacity-tokens
  { user: principal, warehouse-id: uint }
  { token-balance: uint }
)

;; Warehouse statistics
(define-map warehouse-stats
  { warehouse-id: uint }
  {
    total-items-stored: uint,
    total-allocations: uint,
    revenue-generated: uint
  }
)

;; Read-only functions

;; Get warehouse details
(define-read-only (get-warehouse (warehouse-id uint))
  (map-get? warehouses { warehouse-id: warehouse-id })
)

;; Get storage allocation details
(define-read-only (get-storage-allocation (storage-id uint))
  (map-get? storage-allocations { storage-id: storage-id })
)

;; Get item details
(define-read-only (get-item (item-id uint))
  (map-get? inventory-items { item-id: item-id })
)

;; Get warehouse capacity info
(define-read-only (get-warehouse-capacity (warehouse-id uint))
  (match (map-get? warehouses { warehouse-id: warehouse-id })
    warehouse (ok {
      total: (get total-capacity warehouse),
      occupied: (get occupied-capacity warehouse),
      available: (- (get total-capacity warehouse) (get occupied-capacity warehouse))
    })
    (err err-not-found)
  )
)

;; Get utilization percentage (scaled by 100)
(define-read-only (get-utilization-rate (warehouse-id uint))
  (match (map-get? warehouses { warehouse-id: warehouse-id })
    warehouse (ok (/ (* (get occupied-capacity warehouse) u10000) (get total-capacity warehouse)))
    (err err-not-found)
  )
)

;; Check if user has access to warehouse
(define-read-only (has-warehouse-access (user principal) (warehouse-id uint))
  (default-to false (get has-access (map-get? user-warehouses { user: user, warehouse-id: warehouse-id })))
)

;; Get user capacity tokens
(define-read-only (get-capacity-tokens (user principal) (warehouse-id uint))
  (default-to u0 (get token-balance (map-get? capacity-tokens { user: user, warehouse-id: warehouse-id })))
)

;; Get warehouse stats
(define-read-only (get-warehouse-stats (warehouse-id uint))
  (map-get? warehouse-stats { warehouse-id: warehouse-id })
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-warehouses: (var-get total-warehouses),
    total-capacity: (var-get total-capacity),
    total-occupied: (var-get total-occupied),
    global-utilization: (if (> (var-get total-capacity) u0)
      (/ (* (var-get total-occupied) u10000) (var-get total-capacity))
      u0
    )
  })
)

;; Public functions

;; Register a new warehouse
(define-public (register-warehouse (name (string-ascii 64)) (capacity uint) (location (string-ascii 128)))
  (let
    (
      (warehouse-id (+ (var-get warehouse-nonce) u1))
    )
    (asserts! (> capacity u0) err-invalid-input)
    (asserts! (> (len name) u0) err-invalid-input)
    
    (map-set warehouses
      { warehouse-id: warehouse-id }
      {
        owner: tx-sender,
        name: name,
        total-capacity: capacity,
        occupied-capacity: u0,
        location: location,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (map-set user-warehouses
      { user: tx-sender, warehouse-id: warehouse-id }
      { has-access: true }
    )
    
    (map-set warehouse-stats
      { warehouse-id: warehouse-id }
      {
        total-items-stored: u0,
        total-allocations: u0,
        revenue-generated: u0
      }
    )
    
    (var-set warehouse-nonce warehouse-id)
    (var-set total-warehouses (+ (var-get total-warehouses) u1))
    (var-set total-capacity (+ (var-get total-capacity) capacity))
    
    (ok warehouse-id)
  )
)

;; Allocate storage space
(define-public (allocate-storage (warehouse-id uint) (capacity-needed uint) (duration-blocks uint))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
      (available-capacity (- (get total-capacity warehouse) (get occupied-capacity warehouse)))
      (storage-id (+ (var-get storage-nonce) u1))
      (stats (unwrap! (map-get? warehouse-stats { warehouse-id: warehouse-id }) err-not-found))
    )
    (asserts! (get active warehouse) err-invalid-input)
    (asserts! (>= available-capacity capacity-needed) err-insufficient-capacity)
    (asserts! (> capacity-needed u0) err-invalid-input)
    (asserts! (> duration-blocks u0) err-invalid-input)
    
    (map-set storage-allocations
      { storage-id: storage-id }
      {
        warehouse-id: warehouse-id,
        renter: tx-sender,
        capacity-reserved: capacity-needed,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        active: true,
        price-per-unit: u10
      }
    )
    
    (map-set warehouses
      { warehouse-id: warehouse-id }
      (merge warehouse { occupied-capacity: (+ (get occupied-capacity warehouse) capacity-needed) })
    )
    
    (map-set capacity-tokens
      { user: tx-sender, warehouse-id: warehouse-id }
      { token-balance: (+ (get-capacity-tokens tx-sender warehouse-id) capacity-needed) }
    )
    
    (map-set warehouse-stats
      { warehouse-id: warehouse-id }
      (merge stats { total-allocations: (+ (get total-allocations stats) u1) })
    )
    
    (var-set storage-nonce storage-id)
    (var-set total-occupied (+ (var-get total-occupied) capacity-needed))
    
    (ok storage-id)
  )
)

;; Store an item in allocated storage
(define-public (store-item (storage-id uint) (warehouse-id uint) (item-type (string-ascii 64)) (quantity uint))
  (let
    (
      (storage (unwrap! (map-get? storage-allocations { storage-id: storage-id }) err-storage-not-found))
      (item-id (+ (var-get item-nonce) u1))
      (stats (unwrap! (map-get? warehouse-stats { warehouse-id: warehouse-id }) err-not-found))
    )
    (asserts! (is-eq (get renter storage) tx-sender) err-unauthorized)
    (asserts! (get active storage) err-invalid-input)
    (asserts! (is-eq (get warehouse-id storage) warehouse-id) err-invalid-input)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (<= stacks-block-height (get end-block storage)) err-expired)
    
    (map-set inventory-items
      { item-id: item-id }
      {
        storage-id: storage-id,
        warehouse-id: warehouse-id,
        item-type: item-type,
        quantity: quantity,
        stored-at: stacks-block-height,
        expiry-block: (get end-block storage),
        owner: tx-sender
      }
    )
    
    (map-set warehouse-stats
      { warehouse-id: warehouse-id }
      (merge stats { total-items-stored: (+ (get total-items-stored stats) u1) })
    )
    
    (var-set item-nonce item-id)
    
    (ok item-id)
  )
)

;; Release storage allocation
(define-public (release-storage (storage-id uint))
  (let
    (
      (storage (unwrap! (map-get? storage-allocations { storage-id: storage-id }) err-storage-not-found))
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: (get warehouse-id storage) }) err-not-found))
    )
    (asserts! (is-eq (get renter storage) tx-sender) err-unauthorized)
    (asserts! (get active storage) err-invalid-input)
    
    (map-set storage-allocations
      { storage-id: storage-id }
      (merge storage { active: false })
    )
    
    (map-set warehouses
      { warehouse-id: (get warehouse-id storage) }
      (merge warehouse { occupied-capacity: (- (get occupied-capacity warehouse) (get capacity-reserved storage)) })
    )
    
    (map-set capacity-tokens
      { user: tx-sender, warehouse-id: (get warehouse-id storage) }
      { token-balance: (- (get-capacity-tokens tx-sender (get warehouse-id storage)) (get capacity-reserved storage)) }
    )
    
    (var-set total-occupied (- (var-get total-occupied) (get capacity-reserved storage)))
    
    (ok true)
  )
)

;; Update warehouse capacity
(define-public (update-warehouse-capacity (warehouse-id uint) (new-capacity uint))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
      (old-capacity (get total-capacity warehouse))
    )
    (asserts! (is-eq (get owner warehouse) tx-sender) err-unauthorized)
    (asserts! (>= new-capacity (get occupied-capacity warehouse)) err-insufficient-capacity)
    (asserts! (> new-capacity u0) err-invalid-input)
    
    (map-set warehouses
      { warehouse-id: warehouse-id }
      (merge warehouse { total-capacity: new-capacity })
    )
    
    (var-set total-capacity (+ (- (var-get total-capacity) old-capacity) new-capacity))
    
    (ok true)
  )
)

;; Transfer capacity tokens
(define-public (transfer-capacity-tokens (warehouse-id uint) (amount uint) (recipient principal))
  (let
    (
      (sender-balance (get-capacity-tokens tx-sender warehouse-id))
      (recipient-balance (get-capacity-tokens recipient warehouse-id))
    )
    (asserts! (>= sender-balance amount) err-insufficient-capacity)
    (asserts! (> amount u0) err-invalid-input)
    
    (map-set capacity-tokens
      { user: tx-sender, warehouse-id: warehouse-id }
      { token-balance: (- sender-balance amount) }
    )
    
    (map-set capacity-tokens
      { user: recipient, warehouse-id: warehouse-id }
      { token-balance: (+ recipient-balance amount) }
    )
    
    (ok true)
  )
)

;; Deactivate warehouse
(define-public (deactivate-warehouse (warehouse-id uint))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
    )
    (asserts! (is-eq (get owner warehouse) tx-sender) err-unauthorized)
    (asserts! (is-eq (get occupied-capacity warehouse) u0) err-invalid-input)
    
    (map-set warehouses
      { warehouse-id: warehouse-id }
      (merge warehouse { active: false })
    )
    
    (ok true)
  )
)

;; Grant warehouse access to user
(define-public (grant-access (warehouse-id uint) (user principal))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
    )
    (asserts! (is-eq (get owner warehouse) tx-sender) err-unauthorized)
    
    (map-set user-warehouses
      { user: user, warehouse-id: warehouse-id }
      { has-access: true }
    )
    
    (ok true)
  )
)

;; Revoke warehouse access from user
(define-public (revoke-access (warehouse-id uint) (user principal))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
    )
    (asserts! (is-eq (get owner warehouse) tx-sender) err-unauthorized)
    (asserts! (not (is-eq user tx-sender)) err-invalid-input)
    
    (map-set user-warehouses
      { user: user, warehouse-id: warehouse-id }
      { has-access: false }
    )
    
    (ok true)
  )
)

