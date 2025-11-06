;; Achievement Unlocked Registry Smart Contract
;; Awards badges for developer micro-wins and tracks achievement progress

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-unlocked (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-invalid-rarity (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-invalid-category (err u206))

;; Rarity levels
(define-constant rarity-common u1)
(define-constant rarity-uncommon u2)
(define-constant rarity-rare u3)
(define-constant rarity-epic u4)
(define-constant rarity-legendary u5)

;; Achievement categories
(define-constant category-documentation u1)
(define-constant category-testing u2)
(define-constant category-debugging u3)
(define-constant category-productivity u4)
(define-constant category-collaboration u5)

;; Data Variables
(define-data-var total-achievements uint u0)
(define-data-var total-unlocks uint u0)
(define-data-var contract-active bool true)

;; Data Maps

;; Achievement definitions
(define-map achievements
  (string-ascii 50)
  {
    name: (string-ascii 100),
    description: (string-ascii 300),
    rarity: uint,
    category: uint,
    points: uint,
    active: bool,
    total-unlocked: uint
  }
)

;; User achievement unlocks
(define-map user-achievements
  { user: principal, achievement-id: (string-ascii 50) }
  {
    unlocked-at: uint,
    unlock-count: uint
  }
)

;; User statistics
(define-map user-stats
  principal
  {
    total-achievements: uint,
    total-points: uint,
    last-unlock: uint,
    rank: uint
  }
)

;; Achievement categories info
(define-map category-info
  uint
  {
    name: (string-ascii 50),
    description: (string-ascii 200)
  }
)

;; User category progress
(define-map user-category-progress
  { user: principal, category: uint }
  uint
)

;; Leaderboard (simplified - stores top scorers)
(define-map leaderboard-entry
  uint
  {
    user: principal,
    points: uint
  }
)

;; Read-only functions

(define-read-only (get-achievement (achievement-id (string-ascii 50)))
  (ok (map-get? achievements achievement-id))
)

(define-read-only (get-user-achievement (user principal) (achievement-id (string-ascii 50)))
  (ok (map-get? user-achievements { user: user, achievement-id: achievement-id }))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats user))
)

(define-read-only (has-achievement (user principal) (achievement-id (string-ascii 50)))
  (ok (is-some (map-get? user-achievements { user: user, achievement-id: achievement-id })))
)

(define-read-only (get-total-achievements)
  (ok (var-get total-achievements))
)

(define-read-only (get-total-unlocks)
  (ok (var-get total-unlocks))
)

(define-read-only (get-category-info (category-id uint))
  (ok (map-get? category-info category-id))
)

(define-read-only (get-user-category-progress (user principal) (category uint))
  (ok (default-to u0 (map-get? user-category-progress { user: user, category: category })))
)

(define-read-only (is-contract-active)
  (ok (var-get contract-active))
)

;; Private functions

(define-private (is-valid-rarity (rarity uint))
  (and (>= rarity rarity-common) (<= rarity rarity-legendary))
)

(define-private (is-valid-category (category uint))
  (and (>= category category-documentation) (<= category category-collaboration))
)

(define-private (update-user-stats (user principal) (points uint))
  (let
    (
      (current-stats (default-to
        { total-achievements: u0, total-points: u0, last-unlock: u0, rank: u0 }
        (map-get? user-stats user)
      ))
    )
    (map-set user-stats user
      {
        total-achievements: (+ (get total-achievements current-stats) u1),
        total-points: (+ (get total-points current-stats) points),
        last-unlock: stacks-block-height,
        rank: u0
      }
    )
  )
)

(define-private (increment-category-progress (user principal) (category uint))
  (let
    (
      (current-progress (default-to u0 (map-get? user-category-progress { user: user, category: category })))
    )
    (map-set user-category-progress { user: user, category: category } (+ current-progress u1))
  )
)

(define-private (increment-achievement-unlocks (achievement-id (string-ascii 50)))
  (match (map-get? achievements achievement-id)
    achievement
      (map-set achievements achievement-id
        (merge achievement { total-unlocked: (+ (get total-unlocked achievement) u1) })
      )
    false
  )
)

;; Public functions

(define-public (register-achievement 
    (achievement-id (string-ascii 50))
    (name (string-ascii 100))
    (description (string-ascii 300))
    (rarity uint)
    (category uint)
    (points uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? achievements achievement-id)) err-already-exists)
    (asserts! (is-valid-rarity rarity) err-invalid-rarity)
    (asserts! (is-valid-category category) err-invalid-category)
    
    (map-set achievements achievement-id
      {
        name: name,
        description: description,
        rarity: rarity,
        category: category,
        points: points,
        active: true,
        total-unlocked: u0
      }
    )
    
    (var-set total-achievements (+ (var-get total-achievements) u1))
    (ok true)
  )
)

(define-public (unlock-achievement (achievement-id (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (achievement (unwrap! (map-get? achievements achievement-id) err-not-found))
      (existing-unlock (map-get? user-achievements { user: user, achievement-id: achievement-id }))
    )
    (asserts! (var-get contract-active) err-unauthorized)
    (asserts! (get active achievement) err-not-found)
    (asserts! (is-none existing-unlock) err-already-unlocked)
    
    ;; Record unlock
    (map-set user-achievements
      { user: user, achievement-id: achievement-id }
      {
        unlocked-at: stacks-block-height,
        unlock-count: u1
      }
    )
    
    ;; Update statistics
    (update-user-stats user (get points achievement))
    (increment-category-progress user (get category achievement))
    (increment-achievement-unlocks achievement-id)
    (var-set total-unlocks (+ (var-get total-unlocks) u1))
    
    (ok true)
  )
)

(define-public (unlock-achievement-for-user (user principal) (achievement-id (string-ascii 50)))
  (let
    (
      (achievement (unwrap! (map-get? achievements achievement-id) err-not-found))
      (existing-unlock (map-get? user-achievements { user: user, achievement-id: achievement-id }))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get contract-active) err-unauthorized)
    (asserts! (get active achievement) err-not-found)
    (asserts! (is-none existing-unlock) err-already-unlocked)
    
    ;; Record unlock
    (map-set user-achievements
      { user: user, achievement-id: achievement-id }
      {
        unlocked-at: stacks-block-height,
        unlock-count: u1
      }
    )
    
    ;; Update statistics
    (update-user-stats user (get points achievement))
    (increment-category-progress user (get category achievement))
    (increment-achievement-unlocks achievement-id)
    (var-set total-unlocks (+ (var-get total-unlocks) u1))
    
    (ok true)
  )
)

(define-public (toggle-achievement (achievement-id (string-ascii 50)) (active bool))
  (let
    (
      (achievement (unwrap! (map-get? achievements achievement-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set achievements achievement-id (merge achievement { active: active })))
  )
)

(define-public (toggle-contract (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-active active))
  )
)

;; Initialize default categories
(map-set category-info category-documentation
  { name: "Documentation Master", description: "Achievements for reading and writing docs" }
)

(map-set category-info category-testing
  { name: "Testing Champion", description: "Achievements for writing and running tests" }
)

(map-set category-info category-debugging
  { name: "Debug Wizard", description: "Achievements for solving bugs" }
)

(map-set category-info category-productivity
  { name: "Productivity Guru", description: "Achievements for efficient workflows" }
)

(map-set category-info category-collaboration
  { name: "Team Player", description: "Achievements for collaboration and code reviews" }
)

;; Initialize some default achievements
(map-set achievements "read-docs-first"
  {
    name: "RTFM Champion",
    description: "Read the documentation before asking for help",
    rarity: rarity-uncommon,
    category: category-documentation,
    points: u100,
    active: true,
    total-unlocked: u0
  }
)

(map-set achievements "first-test"
  {
    name: "Testing Initiate",
    description: "Write your first test case",
    rarity: rarity-common,
    category: category-testing,
    points: u50,
    active: true,
    total-unlocked: u0
  }
)

(map-set achievements "bug-hunter"
  {
    name: "Bug Hunter",
    description: "Find and fix a critical bug",
    rarity: rarity-rare,
    category: category-debugging,
    points: u200,
    active: true,
    total-unlocked: u0
  }
)

(map-set achievements "tab-closer"
  {
    name: "Tab Terminator",
    description: "Successfully close a browser tab",
    rarity: rarity-common,
    category: category-productivity,
    points: u25,
    active: true,
    total-unlocked: u0
  }
)

(var-set total-achievements u4)

;; title: achievement-unlocked-registry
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

