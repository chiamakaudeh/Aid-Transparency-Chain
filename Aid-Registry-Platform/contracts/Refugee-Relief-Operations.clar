;; Refugee Aid Distribution Platform Smart Contract
;; Decentralized blockchain platform for transparent management of humanitarian assistance
;; programs targeting displaced populations. Facilitates secure beneficiary enrollment,
;; resource inventory management, transparent donation tracking, and equitable distribution
;; of aid resources using priority-based allocation mechanisms.

;; Primary administrator responsible for platform governance and operations
(define-constant aid-program-administrator tx-sender)

;; System error codes for failed operations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-BENEFICIARY-NOT-FOUND (err u1002))
(define-constant ERR-BENEFICIARY-ALREADY-REGISTERED (err u1003))
(define-constant ERR-INVALID-RESOURCE-TYPE (err u1004))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u1005))
(define-constant ERR-INVALID-AMOUNT (err u1006))
(define-constant ERR-DONATION-FAILED (err u1007))
(define-constant ERR-ALREADY-VERIFIED (err u1008))
(define-constant ERR-NOT-VERIFIED (err u1009))
(define-constant ERR-INVALID-PRIORITY-LEVEL (err u1010))
(define-constant ERR-RESOURCE-LIMIT-EXCEEDED (err u1011))
(define-constant ERR-INVALID-INPUT (err u1012))
(define-constant ERR-INVALID-STRING-LENGTH (err u1013))
(define-constant ERR-INVALID-AGE (err u1014))
(define-constant ERR-INVALID-FAMILY-SIZE (err u1015))

;; Platform operational parameters
(define-constant minimum-donation-threshold u1000000)
(define-constant maximum-single-allocation u10000000)
(define-constant supported-resource-categories (list "food" "shelter" "medical" "education" "clothing"))
(define-constant maximum-age-limit u120)
(define-constant maximum-family-size-limit u50)
(define-constant minimum-name-length u1)
(define-constant maximum-name-length u50)
(define-constant minimum-location-length u1)
(define-constant maximum-location-length u100)
(define-constant minimum-role-length u1)
(define-constant maximum-role-length u20)
(define-constant maximum-message-length u200)
(define-constant minimum-requested-amount u1)
(define-constant maximum-requested-amount u1000000)

;; Sequential identifier generator for new beneficiary registrations
(define-data-var beneficiary-id-counter uint u0)

;; Sequential identifier generator for donation records
(define-data-var donation-id-counter uint u0)

;; Cumulative financial contributions received by the platform
(define-data-var total-donations-received uint u0)

;; Total number of individuals enrolled in the assistance program
(define-data-var enrolled-beneficiaries-count uint u0)

;; Total number of successfully completed resource distributions
(define-data-var completed-distributions-count uint u0)

;; Emergency system pause flag for operational suspension
(define-data-var platform-paused bool false)

;; Comprehensive storage for beneficiary personal information and assistance history
;; Maintains detailed profiles enabling targeted aid distribution and tracking
(define-map registered-beneficiaries
  { beneficiary-id: uint }
  {
    account-principal: principal,
    beneficiary-name: (string-ascii 50),
    beneficiary-age: uint,
    family-members-count: uint,
    geographic-location: (string-ascii 100),
    enrollment-timestamp: uint,
    verification-status: bool,
    need-priority-level: uint,
    total-aid-received: uint
  }
)

;; Real-time inventory tracking for available humanitarian resources
;; Monitors stock levels and allocation status by resource type
(define-map aid-resource-inventory
  { resource-type: (string-ascii 9) }
  {
    available-units: uint,
    distributed-units: uint,
    unit-cost-microstx: uint
  }
)

;; Individual resource assignments linking beneficiaries to allocated aid
;; Tracks the complete lifecycle from approval to delivery confirmation
(define-map beneficiary-resource-assignments
  { beneficiary-id: uint, resource-type: (string-ascii 9) }
  {
    allocated-quantity: uint,
    allocation-timestamp: uint,
    delivery-status: (string-ascii 11),
    authorizing-staff: (optional principal)
  }
)

;; Immutable ledger of all financial contributions and resource donations
;; Ensures complete transparency and audit trail for donor accountability
(define-map donor-contribution-ledger
  { donation-id: uint }
  {
    donor-principal: principal,
    donation-value-microstx: uint,
    contributed-resource-type: (string-ascii 9),
    donation-timestamp: uint,
    donor-note: (optional (string-ascii 200))
  }
)

;; Access control registry for personnel authorized to verify beneficiaries
;; Maintains role-based permissions for sensitive platform operations
(define-map platform-staff-registry
  { staff-principal: principal }
  { 
    assigned-role: (string-ascii 20), 
    authorization-timestamp: uint 
  }
)

;; Verifies if the calling address has authorized staff privileges
;; Used for access control on verification and distribution functions
(define-private (check-staff-authorization (caller principal))
  (is-some (map-get? platform-staff-registry { staff-principal: caller }))
)

;; Validates resource type against the list of supported categories
;; Ensures only recognized aid types are processed by the system
(define-private (check-resource-type-valid (resource-name (string-ascii 9)))
  (is-some (index-of supported-resource-categories resource-name))
)

;; Validates priority level falls within the standard 1-5 urgency scale
;; Used to ensure consistent priority scoring across all beneficiaries
(define-private (check-priority-level-valid (priority uint))
  (and (>= priority u1) (<= priority u5))
)

;; Validates text input length against specified minimum and maximum bounds
;; Prevents database issues from empty or excessively long string inputs
(define-private (check-string-length-valid (text-input (string-ascii 200)) (min-len uint) (max-len uint))
  (let ((input-length (len text-input)))
    (and (>= input-length min-len) (<= input-length max-len))
  )
)

;; Validates age input is reasonable and within system limits
;; Ensures data quality for beneficiary demographic information
(define-private (check-age-valid (age uint))
  (and (> age u0) (<= age maximum-age-limit))
)

;; Validates household size is realistic and within acceptable range
;; Prevents data entry errors in family composition reporting
(define-private (check-family-size-valid (size uint))
  (and (>= size u1) (<= size maximum-family-size-limit))
)

;; Retrieves stored profile data for a specific beneficiary
;; Returns none if the beneficiary ID does not exist in the system
(define-private (get-beneficiary-data (beneficiary-id uint))
  (map-get? registered-beneficiaries { beneficiary-id: beneficiary-id })
)

;; Validates principal address is not a burn address or system address
;; Prevents invalid operations with null or reserved addresses
(define-private (check-principal-valid (address principal))
  (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Validates requested allocation amount is within acceptable bounds
;; Prevents zero-value or excessive single-transaction allocations
(define-private (check-allocation-amount-valid (amount uint))
  (and (>= amount minimum-requested-amount) (<= amount maximum-requested-amount))
)

;; Validates optional message content does not exceed maximum length
;; Returns true for null messages or valid-length text
(define-private (check-message-valid (message (optional (string-ascii 200))))
  (match message
    text-content (<= (len text-content) maximum-message-length)
    true
  )
)

;; Calculates adjusted allocation quantity based on urgency and household size
;; Applies multipliers to ensure equitable distribution favoring high-need cases
(define-private (calculate-adjusted-allocation (priority uint) (family-size uint) (base-amount uint))
  (let (
    (urgency-multiplier (if (>= priority u4) u2 u1))
    (family-multiplier (if (> family-size u3) u2 u1))
  )
    (* base-amount urgency-multiplier family-multiplier)
  )
)

;; Checks if the platform is currently operational
;; Returns false if emergency pause is activated
(define-private (check-platform-active)
  (not (var-get platform-paused))
)

;; Authorizes a new staff member to perform verification and distribution operations
;; Restricted to platform administrator only for security
;; @param staff-account: Principal address of the staff member being authorized
;; @param staff-role: Descriptive title or role designation for the staff member
(define-public (authorize-staff-member (staff-account principal) (staff-role (string-ascii 20)))
  (begin
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender aid-program-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (check-principal-valid staff-account) ERR-INVALID-INPUT)
    (asserts! (check-string-length-valid staff-role minimum-role-length maximum-role-length) ERR-INVALID-STRING-LENGTH)
    
    (ok (map-set platform-staff-registry 
      { staff-principal: staff-account }
      { assigned-role: staff-role, authorization-timestamp: block-height }
    ))
  )
)

;; Registers a new refugee beneficiary into the humanitarian aid program
;; Creates comprehensive profile with pending verification status
;; @param name: Full legal or preferred name of the beneficiary
;; @param age: Current age in years
;; @param family-size: Total number of household members including beneficiary
;; @param location: Current residential location or displacement camp
;; @param priority: Urgency level from 1 (low) to 5 (critical)
(define-public (register-beneficiary 
  (name (string-ascii 50))
  (age uint)
  (family-size uint)
  (location (string-ascii 100))
  (priority uint)
)
  (let ((new-beneficiary-id (+ (var-get beneficiary-id-counter) u1)))
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (check-string-length-valid name minimum-name-length maximum-name-length) ERR-INVALID-STRING-LENGTH)
    (asserts! (check-age-valid age) ERR-INVALID-AGE)
    (asserts! (check-family-size-valid family-size) ERR-INVALID-FAMILY-SIZE)
    (asserts! (check-string-length-valid location minimum-location-length maximum-location-length) ERR-INVALID-STRING-LENGTH)
    (asserts! (check-priority-level-valid priority) ERR-INVALID-PRIORITY-LEVEL)
    (asserts! (is-none (map-get? registered-beneficiaries { beneficiary-id: new-beneficiary-id })) ERR-BENEFICIARY-ALREADY-REGISTERED)
    
    (map-set registered-beneficiaries
      { beneficiary-id: new-beneficiary-id }
      {
        account-principal: tx-sender,
        beneficiary-name: name,
        beneficiary-age: age,
        family-members-count: family-size,
        geographic-location: location,
        enrollment-timestamp: block-height,
        verification-status: false,
        need-priority-level: priority,
        total-aid-received: u0
      }
    )
    
    (var-set beneficiary-id-counter new-beneficiary-id)
    (var-set enrolled-beneficiaries-count (+ (var-get enrolled-beneficiaries-count) u1))
    
    (ok new-beneficiary-id)
  )
)

;; Confirms beneficiary identity and eligibility after field verification
;; Authorized staff only - enables beneficiary to receive aid allocations
;; @param beneficiary-id: Unique identifier of the beneficiary to verify
(define-public (verify-beneficiary (beneficiary-id uint))
  (let ((profile (unwrap! (get-beneficiary-data beneficiary-id) ERR-BENEFICIARY-NOT-FOUND)))
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (check-staff-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get verification-status profile)) ERR-ALREADY-VERIFIED)
    
    (ok (map-set registered-beneficiaries
      { beneficiary-id: beneficiary-id }
      (merge profile { verification-status: true })
    ))
  )
)

;; Initializes inventory tracking for a new category of aid resources
;; Sets up the data structure with zero initial quantities
;; @param resource-name: Category identifier for the resource type
;; @param cost-per-unit: Value per unit in microSTX for accounting purposes
(define-public (setup-resource-category 
  (resource-name (string-ascii 9))
  (cost-per-unit uint)
)
  (begin
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender aid-program-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (check-resource-type-valid resource-name) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (> cost-per-unit u0) ERR-INVALID-AMOUNT)
    
    (ok (map-set aid-resource-inventory
      { resource-type: resource-name }
      {
        available-units: u0,
        distributed-units: u0,
        unit-cost-microstx: cost-per-unit
      }
    ))
  )
)

;; Processes a financial donation to fund humanitarian resource procurement
;; Transfers STX from donor and increases available resource inventory
;; @param resource-category: Type of aid resource the donation will purchase
;; @param quantity: Number of resource units the donation will provide
;; @param message: Optional personal message or dedication from the donor
(define-public (donate-resources 
  (resource-category (string-ascii 9))
  (quantity uint)
  (message (optional (string-ascii 200)))
)
  (let (
    (new-donation-id (+ (var-get donation-id-counter) u1))
    (inventory (unwrap! (map-get? aid-resource-inventory { resource-type: resource-category }) ERR-INVALID-RESOURCE-TYPE))
    (donation-amount (* quantity (get unit-cost-microstx inventory)))
  )
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (check-resource-type-valid resource-category) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
    (asserts! (>= donation-amount minimum-donation-threshold) ERR-INVALID-AMOUNT)
    (asserts! (check-message-valid message) ERR-INVALID-STRING-LENGTH)
    
    (unwrap! (stx-transfer? donation-amount tx-sender (as-contract tx-sender)) ERR-DONATION-FAILED)
    
    (map-set donor-contribution-ledger
      { donation-id: new-donation-id }
      {
        donor-principal: tx-sender,
        donation-value-microstx: donation-amount,
        contributed-resource-type: resource-category,
        donation-timestamp: block-height,
        donor-note: message
      }
    )
    
    (map-set aid-resource-inventory
      { resource-type: resource-category }
      (merge inventory { available-units: (+ (get available-units inventory) quantity) })
    )
    
    (var-set donation-id-counter new-donation-id)
    (var-set total-donations-received (+ (var-get total-donations-received) donation-amount))
    
    (ok new-donation-id)
  )
)

;; Allocates aid resources to a verified beneficiary based on assessed need
;; Calculates final allocation using priority and household size multipliers
;; Authorized staff only - creates approved distribution ready for delivery
;; @param beneficiary-id: Unique identifier of the recipient beneficiary
;; @param resource-category: Type of aid resource being allocated
;; @param base-quantity: Initial requested amount before adjustment calculation
(define-public (allocate-aid-resources 
  (beneficiary-id uint)
  (resource-category (string-ascii 9))
  (base-quantity uint)
)
  (begin
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (check-resource-type-valid resource-category) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (check-allocation-amount-valid base-quantity) ERR-INVALID-AMOUNT)
    (asserts! (check-staff-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (profile (unwrap! (get-beneficiary-data beneficiary-id) ERR-BENEFICIARY-NOT-FOUND))
      (inventory (unwrap! (map-get? aid-resource-inventory { resource-type: resource-category }) ERR-INVALID-RESOURCE-TYPE))
      (adjusted-quantity (calculate-adjusted-allocation 
        (get need-priority-level profile)
        (get family-members-count profile)
        base-quantity))
      (final-allocation (if (<= adjusted-quantity maximum-single-allocation) adjusted-quantity base-quantity))
    )
      (asserts! (get verification-status profile) ERR-NOT-VERIFIED)
      (asserts! (>= (get available-units inventory) final-allocation) ERR-INSUFFICIENT-RESOURCES)
      
      (map-set beneficiary-resource-assignments
        { beneficiary-id: beneficiary-id, resource-type: resource-category }
        {
          allocated-quantity: final-allocation,
          allocation-timestamp: block-height,
          delivery-status: "approved",
          authorizing-staff: (some tx-sender)
        }
      )
      
      (map-set aid-resource-inventory
        { resource-type: resource-category }
        (merge inventory {
          available-units: (- (get available-units inventory) final-allocation),
          distributed-units: (+ (get distributed-units inventory) final-allocation)
        })
      )
      
      (map-set registered-beneficiaries
        { beneficiary-id: beneficiary-id }
        (merge profile {
          total-aid-received: (+ (get total-aid-received profile) (* final-allocation (get unit-cost-microstx inventory)))
        })
      )
      
      (var-set completed-distributions-count (+ (var-get completed-distributions-count) u1))
      
      (ok final-allocation)
    )
  )
)

;; Confirms successful physical delivery of allocated resources to beneficiary
;; Updates allocation status to mark distribution as completed
;; Authorized staff only - finalizes the aid delivery transaction
;; @param beneficiary-id: Unique identifier of the recipient beneficiary
;; @param resource-category: Type of aid resource that was delivered
(define-public (confirm-delivery 
  (beneficiary-id uint)
  (resource-category (string-ascii 9))
)
  (let ((assignment (unwrap! (map-get? beneficiary-resource-assignments { beneficiary-id: beneficiary-id, resource-type: resource-category }) ERR-BENEFICIARY-NOT-FOUND)))
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (check-resource-type-valid resource-category) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (check-staff-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    (ok (map-set beneficiary-resource-assignments
      { beneficiary-id: beneficiary-id, resource-type: resource-category }
      (merge assignment { delivery-status: "distributed" })
    ))
  )
)

;; Retrieves comprehensive profile information for a registered beneficiary
;; Returns all stored personal data, verification status, and aid history
;; @param beneficiary-id: Unique identifier of the beneficiary to query
(define-read-only (get-beneficiary-profile (beneficiary-id uint))
  (begin
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (ok (map-get? registered-beneficiaries { beneficiary-id: beneficiary-id }))
  )
)

;; Retrieves current inventory status for a specific resource category
;; Returns available quantity, distributed quantity, and unit cost information
;; @param resource-category: Name of the resource category to query
(define-read-only (get-inventory-status (resource-category (string-ascii 9)))
  (begin
    (asserts! (check-resource-type-valid resource-category) ERR-INVALID-RESOURCE-TYPE)
    (ok (map-get? aid-resource-inventory { resource-type: resource-category }))
  )
)

;; Retrieves allocation details for a specific beneficiary and resource type
;; Returns quantity allocated, timestamp, delivery status, and approving staff
;; @param beneficiary-id: Unique identifier of the beneficiary
;; @param resource-category: Type of resource allocated
(define-read-only (get-allocation-details (beneficiary-id uint) (resource-category (string-ascii 9)))
  (begin
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (check-resource-type-valid resource-category) ERR-INVALID-RESOURCE-TYPE)
    (ok (map-get? beneficiary-resource-assignments { beneficiary-id: beneficiary-id, resource-type: resource-category }))
  )
)

;; Retrieves complete record of a specific donation transaction
;; Returns donor information, amount, resource type, timestamp, and message
;; @param donation-id: Unique identifier of the donation record to query
(define-read-only (get-donation-record (donation-id uint))
  (begin
    (asserts! (> donation-id u0) ERR-INVALID-INPUT)
    (ok (map-get? donor-contribution-ledger { donation-id: donation-id }))
  )
)

;; Retrieves aggregate statistics summarizing platform operations
;; Returns cumulative totals, current counters, and operational status
(define-read-only (get-platform-statistics)
  (ok {
    total-donations-received: (var-get total-donations-received),
    enrolled-beneficiaries-count: (var-get enrolled-beneficiaries-count),
    completed-distributions-count: (var-get completed-distributions-count),
    beneficiary-id-counter: (var-get beneficiary-id-counter),
    donation-id-counter: (var-get donation-id-counter),
    platform-paused: (var-get platform-paused)
  })
)

;; Checks authorization status for a given principal address
;; Returns true if the address has staff privileges, false otherwise
;; @param staff-account: Principal address to verify authorization status
(define-read-only (check-staff-status (staff-account principal))
  (begin
    (asserts! (check-principal-valid staff-account) ERR-INVALID-INPUT)
    (ok (is-some (map-get? platform-staff-registry { staff-principal: staff-account })))
  )
)

;; Returns the complete list of supported resource categories
;; Useful for user interface validation and dropdown population
(define-read-only (get-supported-categories)
  (ok supported-resource-categories)
)

;; Checks current operational status of the platform
;; Returns true if platform is paused, false if operational
(define-read-only (get-pause-status)
  (ok (var-get platform-paused))
)

;; Activates or deactivates emergency platform suspension
;; Administrator only - used for maintenance or critical situations
(define-public (toggle-platform-pause)
  (begin
    (asserts! (is-eq tx-sender aid-program-administrator) ERR-UNAUTHORIZED-ACCESS)
    (ok (var-set platform-paused (not (var-get platform-paused))))
  )
)

;; Removes authorization privileges from a staff member
;; Administrator only - terminates staff access to restricted functions
;; @param staff-account: Principal address of staff member to deauthorize
(define-public (revoke-staff-authorization (staff-account principal))
  (begin
    (asserts! (check-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender aid-program-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (check-principal-valid staff-account) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? platform-staff-registry { staff-principal: staff-account })) ERR-BENEFICIARY-NOT-FOUND)
    
    (ok (map-delete platform-staff-registry { staff-principal: staff-account }))
  )
)