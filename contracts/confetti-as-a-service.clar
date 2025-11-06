;; Confetti-as-a-Service Smart Contract
;; Streams tasteful ASCII confetti to your terminal for micro-win celebrations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-intensity (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-pattern (err u104))
(define-constant err-unauthorized (err u105))

;; Intensity levels (1-5)
(define-constant min-intensity u1)
(define-constant max-intensity u5)

;; Pattern types
(define-constant pattern-classic u1)
(define-constant pattern-rainbow u2)
(define-constant pattern-sparkle u3)
(define-constant pattern-cascade u4)

;; Data Variables
(define-data-var total-celebrations uint u0)
(define-data-var contract-enabled bool true)
(define-data-var base-cost uint u1000)

;; Data Maps

;; User celebration statistics
(define-map user-stats
  principal
  {
    total-celebrations: uint,
    last-celebration: uint,
    favorite-intensity: uint,
    total-spent: uint
  }
)

;; User preferences
(define-map user-preferences
  principal
  {
    default-intensity: uint,
    default-pattern: uint,
    visibility: bool,
    auto-celebrate: bool
  }
)

;; Celebration history (user -> celebration-id -> details)
(define-map celebration-history
  { user: principal, celebration-id: uint }
  {
    intensity: uint,
    pattern: uint,
    timestamp: uint,
    cost: uint
  }
)

;; Pattern definitions
(define-map patterns
  uint
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    enabled: bool
  }
)

;; User celebration counter
(define-map user-celebration-count
  principal
  uint
)

;; Read-only functions

(define-read-only (get-total-celebrations)
  (ok (var-get total-celebrations))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats user))
)

(define-read-only (get-user-preferences (user principal))
  (ok (map-get? user-preferences user))
)

(define-read-only (get-celebration-details (user principal) (celebration-id uint))
  (ok (map-get? celebration-history { user: user, celebration-id: celebration-id }))
)

(define-read-only (get-pattern-info (pattern-id uint))
  (ok (map-get? patterns pattern-id))
)

(define-read-only (get-celebration-cost (intensity uint))
  (ok (* (var-get base-cost) intensity))
)

(define-read-only (is-contract-enabled)
  (ok (var-get contract-enabled))
)

(define-read-only (get-user-celebration-count (user principal))
  (ok (default-to u0 (map-get? user-celebration-count user)))
)

;; Private functions

(define-private (is-valid-intensity (intensity uint))
  (and (>= intensity min-intensity) (<= intensity max-intensity))
)

(define-private (is-valid-pattern (pattern uint))
  (and (>= pattern pattern-classic) (<= pattern pattern-cascade))
)

(define-private (update-user-stats (user principal) (intensity uint) (cost uint))
  (let
    (
      (current-stats (default-to
        { total-celebrations: u0, last-celebration: u0, favorite-intensity: u3, total-spent: u0 }
        (map-get? user-stats user)
      ))
    )
    (map-set user-stats user
      {
        total-celebrations: (+ (get total-celebrations current-stats) u1),
        last-celebration: stacks-block-height,
        favorite-intensity: intensity,
        total-spent: (+ (get total-spent current-stats) cost)
      }
    )
  )
)

(define-private (increment-celebration-count (user principal))
  (let
    (
      (current-count (default-to u0 (map-get? user-celebration-count user)))
    )
    (map-set user-celebration-count user (+ current-count u1))
    (+ current-count u1)
  )
)

;; Public functions

(define-public (celebrate (intensity uint))
  (let
    (
      (user tx-sender)
      (cost (* (var-get base-cost) intensity))
      (celebration-id (increment-celebration-count user))
      (prefs (default-to
        { default-intensity: u3, default-pattern: pattern-classic, visibility: true, auto-celebrate: false }
        (map-get? user-preferences user)
      ))
    )
    (asserts! (var-get contract-enabled) err-unauthorized)
    (asserts! (is-valid-intensity intensity) err-invalid-intensity)
    
    ;; Record celebration
    (map-set celebration-history
      { user: user, celebration-id: celebration-id }
      {
        intensity: intensity,
        pattern: (get default-pattern prefs),
        timestamp: stacks-block-height,
        cost: cost
      }
    )
    
    ;; Update stats
    (update-user-stats user intensity cost)
    (var-set total-celebrations (+ (var-get total-celebrations) u1))
    
    (ok celebration-id)
  )
)

(define-public (celebrate-with-pattern (intensity uint) (pattern uint))
  (let
    (
      (user tx-sender)
      (cost (* (var-get base-cost) intensity))
      (celebration-id (increment-celebration-count user))
    )
    (asserts! (var-get contract-enabled) err-unauthorized)
    (asserts! (is-valid-intensity intensity) err-invalid-intensity)
    (asserts! (is-valid-pattern pattern) err-invalid-pattern)
    
    ;; Record celebration
    (map-set celebration-history
      { user: user, celebration-id: celebration-id }
      {
        intensity: intensity,
        pattern: pattern,
        timestamp: stacks-block-height,
        cost: cost
      }
    )
    
    ;; Update stats
    (update-user-stats user intensity cost)
    (var-set total-celebrations (+ (var-get total-celebrations) u1))
    
    (ok celebration-id)
  )
)

(define-public (set-preferences (intensity uint) (pattern uint) (visibility bool) (auto bool))
  (begin
    (asserts! (is-valid-intensity intensity) err-invalid-intensity)
    (asserts! (is-valid-pattern pattern) err-invalid-pattern)
    
    (ok (map-set user-preferences tx-sender
      {
        default-intensity: intensity,
        default-pattern: pattern,
        visibility: visibility,
        auto-celebrate: auto
      }
    ))
  )
)

(define-public (toggle-contract (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-enabled enabled))
  )
)

(define-public (set-base-cost (new-cost uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set base-cost new-cost))
  )
)

(define-public (register-pattern (pattern-id uint) (name (string-ascii 50)) (description (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? patterns pattern-id)) err-already-exists)
    
    (ok (map-set patterns pattern-id
      {
        name: name,
        description: description,
        enabled: true
      }
    ))
  )
)

;; Initialize default patterns
(map-set patterns pattern-classic
  { name: "Classic Confetti", description: "Traditional multi-colored confetti stream", enabled: true }
)

(map-set patterns pattern-rainbow
  { name: "Rainbow Cascade", description: "Vibrant rainbow-colored celebration", enabled: true }
)

(map-set patterns pattern-sparkle
  { name: "Sparkle Storm", description: "Glittering sparkles and stars", enabled: true }
)

(map-set patterns pattern-cascade
  { name: "Waterfall", description: "Cascading celebration effect", enabled: true }
)

;; title: confetti-as-a-service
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

