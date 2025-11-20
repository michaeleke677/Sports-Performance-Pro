;; Athletic Performance & Achievement Tracker Smart Contract
;; A comprehensive blockchain-based system for managing athlete profiles, recording verified
;; performance metrics, maintaining competitive leaderboards, and issuing achievement-based
;; digital rewards with role-based access control

;; Authorization and validation error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-ATHLETE-NOT-FOUND (err u101))
(define-constant ERR-ATHLETE-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PERFORMANCE-VALUE (err u103))
(define-constant ERR-INVALID-SPORT-TYPE (err u104))
(define-constant ERR-INVALID-TIME-VALUE (err u105))
(define-constant ERR-INVALID-INPUT-PARAMETERS (err u106))

;; Contract deployer with administrative privileges
(define-constant deployer-address tx-sender)

;; Maximum acceptable values for system constraints
(define-constant max-numeric-value u999999999)
(define-constant min-athlete-age u1)
(define-constant max-athlete-age u150)
(define-constant max-string-length u50)
(define-constant max-sport-name-length u20)
(define-constant max-unit-length u10)

;; Core athlete information registry
(define-map athlete-registry
  { athlete-address: principal }
  {
    athlete-name: (string-ascii 50),
    sport-category: (string-ascii 20),
    athlete-age: uint,
    registration-block: uint,
    is-active: bool
  }
)

;; Historical performance data indexed by athlete and sequential identifier
(define-map performance-log
  { athlete-address: principal, performance-id: uint }
  {
    event-description: (string-ascii 50),
    measured-value: uint,
    measurement-unit: (string-ascii 10),
    recording-block: uint,
    is-verified: bool
  }
)

;; Individual athlete performance entry counters
(define-map athlete-performance-count
  { athlete-address: principal }
  { total-performances: uint }
)

;; Global counter tracking all system performance entries
(define-data-var global-performance-counter uint u0)

;; Registry of authorized coaching personnel with verification rights
(define-map coach-registry
  { coach-address: principal }
  { has-authorization: bool }
)

;; Competitive ranking system organized by sport discipline and event type
(define-map leaderboard-registry
  { sport-category: (string-ascii 20), event-name: (string-ascii 50), rank-position: uint }
  { 
    athlete-address: principal,
    performance-value: uint,
    value-unit: (string-ascii 10),
    submission-block: uint
  }
)

;; Leaderboard size tracking for each sport-event combination
(define-map leaderboard-size-tracker
  { sport-category: (string-ascii 20), event-name: (string-ascii 50) }
  { total-entries: uint }
)

;; Achievement blueprint definitions with eligibility criteria
(define-map achievement-blueprint-registry
  { achievement-identifier: uint }
  {
    achievement-title: (string-ascii 50),
    achievement-description: (string-ascii 100),
    criteria-type: (string-ascii 20),
    required-threshold: uint,
    is-sport-specific: bool,
    designated-sport: (optional (string-ascii 20))
  }
)

;; Individual athlete achievement records
(define-map athlete-achievement-log
  { athlete-address: principal, achievement-identifier: uint }
  {
    achievement-block: uint,
    triggering-performance: (optional uint),
    is-verified: bool,
    nft-metadata-uri: (optional (string-ascii 200))
  }
)

;; Achievement statistics per athlete
(define-data-var system-achievement-total uint u0)
(define-map athlete-achievement-statistics
  { athlete-address: principal }
  { achievement-total: uint }
)

;; Validates that a principal address is legitimate and not a burn address
(define-private (is-valid-address (address-to-validate principal))
  (not (is-eq address-to-validate 'SP000000000000000000002Q6VF78))
)

;; Confirms numeric values fall within acceptable system boundaries
(define-private (is-valid-number (number-to-validate uint))
  (and (>= number-to-validate u0) (<= number-to-validate max-numeric-value))
)

;; Verifies age falls within realistic human lifespan range
(define-private (is-age-acceptable (age-to-validate uint))
  (and (>= age-to-validate min-athlete-age) (<= age-to-validate max-athlete-age))
)

;; Ensures string input meets length requirements for processing
(define-private (is-string-valid (string-to-validate (string-ascii 50)))
  (and (> (len string-to-validate) u0) (<= (len string-to-validate) max-string-length))
)

;; Validates sport category string conforms to length constraints
(define-private (is-sport-category-valid (sport-to-validate (string-ascii 20)))
  (and (> (len sport-to-validate) u0) (<= (len sport-to-validate) max-sport-name-length))
)

;; Checks measurement unit string meets formatting requirements
(define-private (is-measurement-unit-valid (unit-to-validate (string-ascii 10)))
  (and (> (len unit-to-validate) u0) (<= (len unit-to-validate) max-unit-length))
)

;; Creates a new athlete profile with validated registration data
(define-public (register-new-athlete (new-athlete-address principal) 
                                      (full-name (string-ascii 50)) 
                                      (primary-sport (string-ascii 20)) 
                                      (current-age uint))
  (let 
    (
      (validated-athlete new-athlete-address)
      (validated-name full-name)
      (validated-sport primary-sport)
      (validated-age current-age)
    )
    ;; Ensure all registration inputs meet system validation standards
    (asserts! (is-valid-address validated-athlete) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (is-string-valid validated-name) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (is-sport-category-valid validated-sport) ERR-INVALID-SPORT-TYPE)
    (asserts! (is-age-acceptable validated-age) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Block duplicate registrations for existing athletes
    (asserts! (is-none (map-get? athlete-registry { athlete-address: validated-athlete })) ERR-ATHLETE-ALREADY-EXISTS)
    
    ;; Persist athlete profile with blockchain timestamp
    (map-set athlete-registry 
      { athlete-address: validated-athlete }
      {
        athlete-name: validated-name,
        sport-category: validated-sport,
        athlete-age: validated-age,
        registration-block: block-height,
        is-active: true
      }
    )
    
    ;; Initialize performance tracking counter for new athlete
    (map-set athlete-performance-count
      { athlete-address: validated-athlete }
      { total-performances: u0 }
    )
    
    (ok true)
  )
)

;; Records a new performance entry with proper authorization checks
(define-public (submit-performance-record (target-athlete-address principal)
                                          (event-description (string-ascii 50))
                                          (performance-value uint)
                                          (value-unit (string-ascii 10)))
  (let 
    (
      (validated-athlete target-athlete-address)
      (validated-event event-description)
      (validated-value performance-value)
      (validated-unit value-unit)
      (athlete-current-count (default-to { total-performances: u0 } 
                                          (map-get? athlete-performance-count { athlete-address: validated-athlete })))
      (new-performance-id (+ (get total-performances athlete-current-count) u1))
      (caller-has-permission (or (is-eq tx-sender validated-athlete)
                                 (is-some (map-get? coach-registry { coach-address: tx-sender }))
                                 (is-eq tx-sender deployer-address)))
      (athlete-profile-data (map-get? athlete-registry { athlete-address: validated-athlete }))
    )
    
    ;; Validate all performance submission inputs
    (asserts! (is-valid-address validated-athlete) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (is-string-valid validated-event) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (and (> validated-value u0) (is-valid-number validated-value)) ERR-INVALID-PERFORMANCE-VALUE)
    (asserts! (is-measurement-unit-valid validated-unit) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Confirm caller authorization and athlete registration status
    (asserts! caller-has-permission ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some athlete-profile-data) ERR-ATHLETE-NOT-FOUND)
    
    ;; Store performance record with pending verification status
    (map-set performance-log
      { athlete-address: validated-athlete, performance-id: new-performance-id }
      {
        event-description: validated-event,
        measured-value: validated-value,
        measurement-unit: validated-unit,
        recording-block: block-height,
        is-verified: false
      }
    )
    
    ;; Update athlete's individual performance counter
    (map-set athlete-performance-count
      { athlete-address: validated-athlete }
      { total-performances: new-performance-id }
    )
    
    ;; Increment global system performance counter
    (var-set global-performance-counter (+ (var-get global-performance-counter) u1))
    
    ;; Process competitive ranking and return results
    (let 
      (
        (athlete-sport-discipline (get sport-category (unwrap-panic athlete-profile-data)))
        (assigned-rank (process-leaderboard-update validated-athlete athlete-sport-discipline validated-event validated-value validated-unit))
      )
      (ok { performance-id: new-performance-id, leaderboard-rank: assigned-rank })
    )
  )
)

;; Marks a performance record as officially verified by authorized personnel
(define-public (verify-performance-record (target-athlete-address principal) (target-performance-id uint))
  (let 
    (
      (validated-athlete target-athlete-address)
      (validated-performance-id target-performance-id)
      (performance-data (map-get? performance-log { athlete-address: validated-athlete, performance-id: validated-performance-id }))
      (caller-can-verify (or (is-eq tx-sender deployer-address)
                             (is-some (map-get? coach-registry { coach-address: tx-sender }))))
    )
    
    ;; Validate verification request parameters
    (asserts! (is-valid-address validated-athlete) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (and (> validated-performance-id u0) (is-valid-number validated-performance-id)) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Ensure caller has verification authority and record exists
    (asserts! caller-can-verify ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some performance-data) ERR-ATHLETE-NOT-FOUND)
    
    ;; Update performance record verification status
    (map-set performance-log
      { athlete-address: validated-athlete, performance-id: validated-performance-id }
      (merge (unwrap-panic performance-data) { is-verified: true })
    )
    
    (ok true)
  )
)

;; Grants coaching authorization to specified principal
(define-public (authorize-coach (new-coach-address principal))
  (let 
    (
      (validated-coach new-coach-address)
    )
    ;; Validate coach address and verify administrative privileges
    (asserts! (is-valid-address validated-coach) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Register coach with authorization privileges
    (map-set coach-registry
      { coach-address: validated-coach }
      { has-authorization: true }
    )
    (ok true)
  )
)

;; Revokes coaching authorization from specified principal
(define-public (revoke-coach-authorization (target-coach-address principal))
  (let 
    (
      (validated-coach target-coach-address)
    )
    ;; Verify coach address and administrator authority
    (asserts! (is-valid-address validated-coach) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Remove coach authorization entry from registry
    (map-delete coach-registry { coach-address: validated-coach })
    (ok true)
  )
)

;; Sets athlete profile to inactive status while preserving historical data
(define-public (deactivate-athlete-profile (target-athlete-address principal))
  (let 
    (
      (validated-athlete target-athlete-address)
      (athlete-profile-data (map-get? athlete-registry { athlete-address: validated-athlete }))
      (caller-authorized (or (is-eq tx-sender validated-athlete) (is-eq tx-sender deployer-address)))
    )
    
    ;; Validate athlete address format
    (asserts! (is-valid-address validated-athlete) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Verify authorization and athlete existence
    (asserts! caller-authorized ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some athlete-profile-data) ERR-ATHLETE-NOT-FOUND)
    
    ;; Update profile active status flag
    (map-set athlete-registry
      { athlete-address: validated-athlete }
      (merge (unwrap-panic athlete-profile-data) { is-active: false })
    )
    
    (ok true)
  )
)

;; Initializes achievement system with predefined achievement templates
(define-public (initialize-achievement-system)
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Achievement for first performance submission
    (map-set achievement-blueprint-registry
      { achievement-identifier: u1 }
      {
        achievement-title: "First Steps",
        achievement-description: "Record your first performance",
        criteria-type: "performance-count",
        required-threshold: u1,
        is-sport-specific: false,
        designated-sport: none
      }
    )
    
    ;; Achievement for consistent performance tracking
    (map-set achievement-blueprint-registry
      { achievement-identifier: u2 }
      {
        achievement-title: "Consistent Performer",
        achievement-description: "Record 10 performances",
        criteria-type: "performance-count",
        required-threshold: u10,
        is-sport-specific: false,
        designated-sport: none
      }
    )
    
    ;; Achievement for verified athlete credibility
    (map-set achievement-blueprint-registry
      { achievement-identifier: u3 }
      {
        achievement-title: "Verified Athlete",
        achievement-description: "Get 5 verified performance records",
        criteria-type: "verified-records",
        required-threshold: u5,
        is-sport-specific: false,
        designated-sport: none
      }
    )
    
    (var-set system-achievement-total u3)
    (ok true)
  )
)

;; Awards achievement badge to athlete with optional performance reference
(define-public (award-achievement (recipient-athlete-address principal) 
                                  (achievement-id uint) 
                                  (triggering-performance-id (optional uint)))
  (let 
    (
      (validated-athlete recipient-athlete-address)
      (validated-achievement achievement-id)
      (validated-trigger triggering-performance-id)
      (achievement-template (map-get? achievement-blueprint-registry { achievement-identifier: validated-achievement }))
      (existing-achievement (map-get? athlete-achievement-log { athlete-address: validated-athlete, achievement-identifier: validated-achievement }))
      (athlete-achievement-stats (default-to { achievement-total: u0 } 
                                             (map-get? athlete-achievement-statistics { athlete-address: validated-athlete })))
      (caller-can-award (or (is-eq tx-sender deployer-address)
                           (is-some (map-get? coach-registry { coach-address: tx-sender }))))
    )
    
    ;; Validate award request parameters
    (asserts! (is-valid-address validated-athlete) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (and (> validated-achievement u0) (is-valid-number validated-achievement)) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (match validated-trigger
                performance-ref (and (> performance-ref u0) (is-valid-number performance-ref))
                true) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Verify authorization and prevent duplicate awards
    (asserts! caller-can-award ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some achievement-template) ERR-ATHLETE-NOT-FOUND)
    (asserts! (is-none existing-achievement) ERR-ATHLETE-ALREADY-EXISTS)
    (asserts! (is-some (map-get? athlete-registry { athlete-address: validated-athlete })) ERR-ATHLETE-NOT-FOUND)
    
    ;; Record achievement award with blockchain timestamp
    (map-set athlete-achievement-log
      { athlete-address: validated-athlete, achievement-identifier: validated-achievement }
      {
        achievement-block: block-height,
        triggering-performance: validated-trigger,
        is-verified: true,
        nft-metadata-uri: none
      }
    )
    
    ;; Update athlete's achievement statistics
    (map-set athlete-achievement-statistics
      { athlete-address: validated-athlete }
      { achievement-total: (+ (get achievement-total athlete-achievement-stats) u1) }
    )
    
    (ok true)
  )
)

;; Internal function to update competitive leaderboard with new performance
(define-private (process-leaderboard-update (athlete-address principal) 
                                            (sport-discipline (string-ascii 20))
                                            (event-name (string-ascii 50))
                                            (performance-value uint)
                                            (measurement-unit (string-ascii 10)))
  (let 
    (
      (current-leaderboard-size (default-to { total-entries: u0 } 
                                            (map-get? leaderboard-size-tracker { sport-category: sport-discipline, event-name: event-name })))
      (next-rank-position (+ (get total-entries current-leaderboard-size) u1))
    )
    
    ;; Insert athlete performance into leaderboard at next available position
    (map-set leaderboard-registry
      { sport-category: sport-discipline, event-name: event-name, rank-position: next-rank-position }
      {
        athlete-address: athlete-address,
        performance-value: performance-value,
        value-unit: measurement-unit,
        submission-block: block-height
      }
    )
    
    ;; Update leaderboard size counter
    (map-set leaderboard-size-tracker
      { sport-category: sport-discipline, event-name: event-name }
      { total-entries: next-rank-position }
    )
    
    next-rank-position
  )
)

;; Computes achievement eligibility based on athlete's performance history
(define-private (compute-achievement-eligibility (target-athlete-address principal))
  (let 
    (
      (performance-total (get total-performances (get-athlete-total-performances target-athlete-address)))
    )
    performance-total
  )
)

;; Retrieves complete athlete profile information
(define-read-only (get-athlete-profile-data (target-athlete-address principal))
  (if (is-valid-address target-athlete-address)
    (map-get? athlete-registry { athlete-address: target-athlete-address })
    none
  )
)

;; Fetches specific performance record by athlete and identifier
(define-read-only (get-performance-record (target-athlete-address principal) (performance-identifier uint))
  (if (and (is-valid-address target-athlete-address) (is-valid-number performance-identifier))
    (map-get? performance-log { athlete-address: target-athlete-address, performance-id: performance-identifier })
    none
  )
)

;; Returns total count of performance records for specified athlete
(define-read-only (get-athlete-total-performances (target-athlete-address principal))
  (if (is-valid-address target-athlete-address)
    (default-to { total-performances: u0 } 
                (map-get? athlete-performance-count { athlete-address: target-athlete-address }))
    { total-performances: u0 }
  )
)

;; Checks whether athlete profile is currently in active status
(define-read-only (check-athlete-active-status (target-athlete-address principal))
  (if (is-valid-address target-athlete-address)
    (match (map-get? athlete-registry { athlete-address: target-athlete-address })
      profile-info (get is-active profile-info)
      false
    )
    false
  )
)

;; Determines if specified principal has coaching privileges
(define-read-only (check-coach-authorization-status (coach-address principal))
  (if (is-valid-address coach-address)
    (is-some (map-get? coach-registry { coach-address: coach-address }))
    false
  )
)

;; Verifies if performance record has been officially verified
(define-read-only (check-performance-verification-status (target-athlete-address principal) (performance-identifier uint))
  (if (and (is-valid-address target-athlete-address) (is-valid-number performance-identifier))
    (match (map-get? performance-log { athlete-address: target-athlete-address, performance-id: performance-identifier })
      performance-info (get is-verified performance-info)
      false
    )
    false
  )
)

;; Returns the contract deployer's principal address
(define-read-only (get-contract-administrator)
  deployer-address
)

;; Returns aggregate count of all performance records across system
(define-read-only (get-global-performance-total)
  (var-get global-performance-counter)
)

;; Retrieves athlete's most recently submitted performance record
(define-read-only (get-most-recent-performance (target-athlete-address principal))
  (if (is-valid-address target-athlete-address)
    (let 
      (
        (most-recent-id (get total-performances (get-athlete-total-performances target-athlete-address)))
      )
      (if (> most-recent-id u0)
        (map-get? performance-log { athlete-address: target-athlete-address, performance-id: most-recent-id })
        none
      )
    )
    none
  )
)

;; Direct performance record lookup by identifier
(define-read-only (lookup-performance-by-id (target-athlete-address principal) (performance-identifier uint))
  (if (and (is-valid-address target-athlete-address) (is-valid-number performance-identifier))
    (map-get? performance-log { athlete-address: target-athlete-address, performance-id: performance-identifier })
    none
  )
)

;; Confirms existence of specific performance record in system
(define-read-only (verify-performance-existence (target-athlete-address principal) (performance-identifier uint))
  (if (and (is-valid-address target-athlete-address) (is-valid-number performance-identifier))
    (is-some (map-get? performance-log { athlete-address: target-athlete-address, performance-id: performance-identifier }))
    false
  )
)

;; Retrieves leaderboard entry at specified rank position
(define-read-only (get-leaderboard-entry-by-rank (sport-discipline (string-ascii 20)) 
                                                  (event-name (string-ascii 50)) 
                                                  (rank-position uint))
  (if (and (is-sport-category-valid sport-discipline) (is-string-valid event-name) (is-valid-number rank-position))
    (map-get? leaderboard-registry { sport-category: sport-discipline, event-name: event-name, rank-position: rank-position })
    none
  )
)

;; Returns total number of entries in specified leaderboard
(define-read-only (get-leaderboard-total-entries (sport-discipline (string-ascii 20)) (event-name (string-ascii 50)))
  (if (and (is-sport-category-valid sport-discipline) (is-string-valid event-name))
    (default-to { total-entries: u0 } 
                (map-get? leaderboard-size-tracker { sport-category: sport-discipline, event-name: event-name }))
    { total-entries: u0 }
  )
)

;; Fetches athlete's initial performance record submission
(define-read-only (get-first-performance-record (target-athlete-address principal))
  (if (is-valid-address target-athlete-address)
    (map-get? performance-log { athlete-address: target-athlete-address, performance-id: u1 })
    none
  )
)

;; Checks if athlete has earned specific achievement
(define-read-only (verify-achievement-earned (target-athlete-address principal) (achievement-id uint))
  (if (and (is-valid-address target-athlete-address) (is-valid-number achievement-id))
    (is-some (map-get? athlete-achievement-log { athlete-address: target-athlete-address, achievement-identifier: achievement-id }))
    false
  )
)

;; Retrieves complete details of athlete's earned achievement
(define-read-only (get-athlete-achievement-details (target-athlete-address principal) (achievement-id uint))
  (if (and (is-valid-address target-athlete-address) (is-valid-number achievement-id))
    (map-get? athlete-achievement-log { athlete-address: target-athlete-address, achievement-identifier: achievement-id })
    none
  )
)

;; Fetches achievement template definition and eligibility criteria
(define-read-only (get-achievement-blueprint (achievement-id uint))
  (if (is-valid-number achievement-id)
    (map-get? achievement-blueprint-registry { achievement-identifier: achievement-id })
    none
  )
)

;; Returns total number of achievements earned by athlete
(define-read-only (get-athlete-achievement-total (target-athlete-address principal))
  (if (is-valid-address target-athlete-address)
    (default-to { achievement-total: u0 } 
                (map-get? athlete-achievement-statistics { athlete-address: target-athlete-address }))
    { achievement-total: u0 }
  )
)