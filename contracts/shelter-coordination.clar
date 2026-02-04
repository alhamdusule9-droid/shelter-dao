;; ShelterDAO - Decentralized Emergency Housing Coordination System
;; This contract manages emergency shelter registration, resource allocation,
;; supply tracking, and coordinator roles for humanitarian crisis response.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-shelter-not-found (err u102))
(define-constant err-shelter-exists (err u103))
(define-constant err-insufficient-capacity (err u104))
(define-constant err-invalid-allocation (err u105))
(define-constant err-allocation-not-found (err u106))
(define-constant err-invalid-quantity (err u107))
(define-constant err-shelter-inactive (err u108))
(define-constant err-coordinator-exists (err u109))
(define-constant err-coordinator-not-found (err u110))
(define-constant err-invalid-priority (err u111))
(define-constant err-supply-not-found (err u112))

;; Role levels
(define-constant role-admin u3)
(define-constant role-coordinator u2)
(define-constant role-shelter-manager u1)

;; Shelter types
(define-constant shelter-type-temporary u1)
(define-constant shelter-type-longterm u2)
(define-constant shelter-type-medical u3)
(define-constant shelter-type-family u4)

;; Priority levels for allocation
(define-constant priority-critical u3)
(define-constant priority-high u2)
(define-constant priority-normal u1)

;; Data Variables
(define-data-var shelter-counter uint u0)
(define-data-var allocation-counter uint u0)
(define-data-var supply-record-counter uint u0)
(define-data-var total-shelters-registered uint u0)
(define-data-var total-occupants uint u0)

;; Data Maps

;; Coordinator roles and permissions
(define-map coordinators
  principal
  {
    role: uint,
    active: bool,
    assigned-shelter: (optional uint),
    added-at: uint
  }
)

;; Shelter registry with detailed information
(define-map shelters
  uint
  {
    manager: principal,
    name: (string-ascii 100),
    location: (string-ascii 150),
    shelter-type: uint,
    total-capacity: uint,
    current-occupancy: uint,
    has-medical: bool,
    has-kitchen: bool,
    has-security: bool,
    active: bool,
    registered-at: uint,
    last-updated: uint
  }
)

;; Allocation tracking for individuals/families
(define-map allocations
  uint
  {
    shelter-id: uint,
    occupant-id: (string-ascii 50),
    occupant-name: (string-ascii 100),
    family-size: uint,
    priority-level: uint,
    checked-in: bool,
    allocated-by: principal,
    allocated-at: uint,
    checked-in-at: (optional uint),
    checked-out-at: (optional uint),
    special-needs: (string-ascii 200)
  }
)

;; Supply inventory per shelter
(define-map shelter-supplies
  { shelter-id: uint, supply-type: (string-ascii 30) }
  {
    quantity: uint,
    unit: (string-ascii 20),
    last-updated: uint,
    critical-threshold: uint
  }
)

;; Supply donation and distribution records
(define-map supply-records
  uint
  {
    shelter-id: uint,
    supply-type: (string-ascii 30),
    quantity: uint,
    is-donation: bool,
    recorded-by: principal,
    recorded-at: uint,
    notes: (string-ascii 150)
  }
)

;; Allocation index by occupant ID for quick lookup
(define-map occupant-allocation-index
  (string-ascii 50)
  uint
)

;; Private Functions

;; Check if caller has minimum required role
(define-private (has-role (required-role uint))
  (let ((coordinator-data (map-get? coordinators tx-sender)))
    (if (is-eq tx-sender contract-owner)
      true
      (match coordinator-data
        coord (and (get active coord) (>= (get role coord) required-role))
        false
      )
    )
  )
)

;; Check if shelter exists and is active
(define-private (is-shelter-active (shelter-id uint))
  (match (map-get? shelters shelter-id)
    shelter (get active shelter)
    false
  )
)

;; Calculate available capacity for a shelter
(define-private (get-available-capacity (shelter-id uint))
  (match (map-get? shelters shelter-id)
    shelter (- (get total-capacity shelter) (get current-occupancy shelter))
    u0
  )
)

;; Public Functions - Coordinator Management

;; Add a new coordinator
(define-public (add-coordinator (coordinator principal) (role uint) (assigned-shelter (optional uint)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? coordinators coordinator)) err-coordinator-exists)
    (asserts! (or (is-eq role role-admin) (is-eq role role-coordinator) (is-eq role role-shelter-manager)) err-not-authorized)
    (ok (map-set coordinators coordinator {
      role: role,
      active: true,
      assigned-shelter: assigned-shelter,
      added-at: stacks-block-height
    }))
  )
)

;; Update coordinator status
(define-public (update-coordinator-status (coordinator principal) (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? coordinators coordinator)) err-coordinator-not-found)
    (match (map-get? coordinators coordinator)
      coord (ok (map-set coordinators coordinator (merge coord { active: active })))
      err-coordinator-not-found
    )
  )
)

;; Public Functions - Shelter Management

;; Register a new emergency shelter
(define-public (register-shelter 
  (name (string-ascii 100))
  (location (string-ascii 150))
  (shelter-type uint)
  (total-capacity uint)
  (has-medical bool)
  (has-kitchen bool)
  (has-security bool)
)
  (let
    (
      (new-shelter-id (+ (var-get shelter-counter) u1))
    )
    (asserts! (has-role role-coordinator) err-not-authorized)
    (asserts! (> total-capacity u0) err-invalid-quantity)
    (var-set shelter-counter new-shelter-id)
    (var-set total-shelters-registered (+ (var-get total-shelters-registered) u1))
    (ok (map-set shelters new-shelter-id {
      manager: tx-sender,
      name: name,
      location: location,
      shelter-type: shelter-type,
      total-capacity: total-capacity,
      current-occupancy: u0,
      has-medical: has-medical,
      has-kitchen: has-kitchen,
      has-security: has-security,
      active: true,
      registered-at: stacks-block-height,
      last-updated: stacks-block-height
    }))
  )
)

;; Update shelter capacity
(define-public (update-shelter-capacity (shelter-id uint) (new-capacity uint))
  (begin
    (asserts! (has-role role-coordinator) err-not-authorized)
    (asserts! (> new-capacity u0) err-invalid-quantity)
    (match (map-get? shelters shelter-id)
      shelter
        (begin
          (asserts! (>= new-capacity (get current-occupancy shelter)) err-insufficient-capacity)
          (ok (map-set shelters shelter-id (merge shelter {
            total-capacity: new-capacity,
            last-updated: stacks-block-height
          })))
        )
      err-shelter-not-found
    )
  )
)

;; Toggle shelter active status
(define-public (set-shelter-status (shelter-id uint) (active bool))
  (begin
    (asserts! (has-role role-coordinator) err-not-authorized)
    (match (map-get? shelters shelter-id)
      shelter (ok (map-set shelters shelter-id (merge shelter {
        active: active,
        last-updated: stacks-block-height
      })))
      err-shelter-not-found
    )
  )
)

;; Public Functions - Allocation Management

;; Allocate shelter space to an individual or family
(define-public (allocate-shelter
  (shelter-id uint)
  (occupant-id (string-ascii 50))
  (occupant-name (string-ascii 100))
  (family-size uint)
  (priority-level uint)
  (special-needs (string-ascii 200))
)
  (let
    (
      (new-allocation-id (+ (var-get allocation-counter) u1))
      (available-capacity (get-available-capacity shelter-id))
    )
    (asserts! (has-role role-shelter-manager) err-not-authorized)
    (asserts! (is-shelter-active shelter-id) err-shelter-inactive)
    (asserts! (> family-size u0) err-invalid-allocation)
    (asserts! (>= available-capacity family-size) err-insufficient-capacity)
    (asserts! (is-none (map-get? occupant-allocation-index occupant-id)) err-invalid-allocation)
    (asserts! (or (is-eq priority-level priority-normal) (is-eq priority-level priority-high) (is-eq priority-level priority-critical)) err-invalid-priority)
    
    (match (map-get? shelters shelter-id)
      shelter
        (begin
          (map-set shelters shelter-id (merge shelter {
            current-occupancy: (+ (get current-occupancy shelter) family-size),
            last-updated: stacks-block-height
          }))
          (map-set allocations new-allocation-id {
            shelter-id: shelter-id,
            occupant-id: occupant-id,
            occupant-name: occupant-name,
            family-size: family-size,
            priority-level: priority-level,
            checked-in: false,
            allocated-by: tx-sender,
            allocated-at: stacks-block-height,
            checked-in-at: none,
            checked-out-at: none,
            special-needs: special-needs
          })
          (map-set occupant-allocation-index occupant-id new-allocation-id)
          (var-set allocation-counter new-allocation-id)
          (var-set total-occupants (+ (var-get total-occupants) family-size))
          (ok new-allocation-id)
        )
      err-shelter-not-found
    )
  )
)

;; Check-in an allocated occupant
(define-public (check-in-occupant (allocation-id uint))
  (begin
    (asserts! (has-role role-shelter-manager) err-not-authorized)
    (match (map-get? allocations allocation-id)
      allocation
        (begin
          (asserts! (not (get checked-in allocation)) err-invalid-allocation)
          (ok (map-set allocations allocation-id (merge allocation {
            checked-in: true,
            checked-in-at: (some stacks-block-height)
          })))
        )
      err-allocation-not-found
    )
  )
)

;; Check-out an occupant and free up capacity
(define-public (check-out-occupant (allocation-id uint))
  (begin
    (asserts! (has-role role-shelter-manager) err-not-authorized)
    (match (map-get? allocations allocation-id)
      allocation
        (begin
          (asserts! (get checked-in allocation) err-invalid-allocation)
          (asserts! (is-none (get checked-out-at allocation)) err-invalid-allocation)
          (match (map-get? shelters (get shelter-id allocation))
            shelter
              (begin
                (map-set shelters (get shelter-id allocation) (merge shelter {
                  current-occupancy: (- (get current-occupancy shelter) (get family-size allocation)),
                  last-updated: stacks-block-height
                }))
                (map-set allocations allocation-id (merge allocation {
                  checked-out-at: (some stacks-block-height)
                }))
                (var-set total-occupants (- (var-get total-occupants) (get family-size allocation)))
                (ok true)
              )
            err-shelter-not-found
          )
        )
      err-allocation-not-found
    )
  )
)

;; Public Functions - Supply Management

;; Initialize supply tracking for a shelter
(define-public (initialize-supply
  (shelter-id uint)
  (supply-type (string-ascii 30))
  (initial-quantity uint)
  (unit (string-ascii 20))
  (critical-threshold uint)
)
  (begin
    (asserts! (has-role role-shelter-manager) err-not-authorized)
    (asserts! (is-some (map-get? shelters shelter-id)) err-shelter-not-found)
    (ok (map-set shelter-supplies { shelter-id: shelter-id, supply-type: supply-type } {
      quantity: initial-quantity,
      unit: unit,
      last-updated: stacks-block-height,
      critical-threshold: critical-threshold
    }))
  )
)

;; Record supply donation
(define-public (record-donation
  (shelter-id uint)
  (supply-type (string-ascii 30))
  (quantity uint)
  (notes (string-ascii 150))
)
  (let
    (
      (new-record-id (+ (var-get supply-record-counter) u1))
      (supply-key { shelter-id: shelter-id, supply-type: supply-type })
    )
    (asserts! (has-role role-shelter-manager) err-not-authorized)
    (asserts! (is-some (map-get? shelters shelter-id)) err-shelter-not-found)
    (asserts! (> quantity u0) err-invalid-quantity)
    
    (match (map-get? shelter-supplies supply-key)
      supply
        (begin
          (map-set shelter-supplies supply-key (merge supply {
            quantity: (+ (get quantity supply) quantity),
            last-updated: stacks-block-height
          }))
          (map-set supply-records new-record-id {
            shelter-id: shelter-id,
            supply-type: supply-type,
            quantity: quantity,
            is-donation: true,
            recorded-by: tx-sender,
            recorded-at: stacks-block-height,
            notes: notes
          })
          (var-set supply-record-counter new-record-id)
          (ok new-record-id)
        )
      err-supply-not-found
    )
  )
)

;; Record supply distribution
(define-public (record-distribution
  (shelter-id uint)
  (supply-type (string-ascii 30))
  (quantity uint)
  (notes (string-ascii 150))
)
  (let
    (
      (new-record-id (+ (var-get supply-record-counter) u1))
      (supply-key { shelter-id: shelter-id, supply-type: supply-type })
    )
    (asserts! (has-role role-shelter-manager) err-not-authorized)
    (asserts! (is-some (map-get? shelters shelter-id)) err-shelter-not-found)
    (asserts! (> quantity u0) err-invalid-quantity)
    
    (match (map-get? shelter-supplies supply-key)
      supply
        (begin
          (asserts! (>= (get quantity supply) quantity) err-insufficient-capacity)
          (map-set shelter-supplies supply-key (merge supply {
            quantity: (- (get quantity supply) quantity),
            last-updated: stacks-block-height
          }))
          (map-set supply-records new-record-id {
            shelter-id: shelter-id,
            supply-type: supply-type,
            quantity: quantity,
            is-donation: false,
            recorded-by: tx-sender,
            recorded-at: stacks-block-height,
            notes: notes
          })
          (var-set supply-record-counter new-record-id)
          (ok new-record-id)
        )
      err-supply-not-found
    )
  )
)

;; Read-only Functions - Shelter Queries

;; Get shelter details
(define-read-only (get-shelter-info (shelter-id uint))
  (map-get? shelters shelter-id)
)

;; Get available capacity for a shelter
(define-read-only (get-shelter-availability (shelter-id uint))
  (match (map-get? shelters shelter-id)
    shelter (ok {
      shelter-id: shelter-id,
      total-capacity: (get total-capacity shelter),
      current-occupancy: (get current-occupancy shelter),
      available-spaces: (- (get total-capacity shelter) (get current-occupancy shelter)),
      active: (get active shelter)
    })
    err-shelter-not-found
  )
)

;; Get allocation details
(define-read-only (get-allocation-info (allocation-id uint))
  (map-get? allocations allocation-id)
)

;; Get allocation by occupant ID
(define-read-only (get-allocation-by-occupant (occupant-id (string-ascii 50)))
  (match (map-get? occupant-allocation-index occupant-id)
    allocation-id (map-get? allocations allocation-id)
    none
  )
)

;; Get supply inventory for a shelter
(define-read-only (get-supply-inventory (shelter-id uint) (supply-type (string-ascii 30)))
  (map-get? shelter-supplies { shelter-id: shelter-id, supply-type: supply-type })
)

;; Get supply record details
(define-read-only (get-supply-record (record-id uint))
  (map-get? supply-records record-id)
)

;; Check if supply is below critical threshold
(define-read-only (is-supply-critical (shelter-id uint) (supply-type (string-ascii 30)))
  (match (map-get? shelter-supplies { shelter-id: shelter-id, supply-type: supply-type })
    supply (ok (< (get quantity supply) (get critical-threshold supply)))
    err-supply-not-found
  )
)

;; Get coordinator information
(define-read-only (get-coordinator-info (coordinator principal))
  (map-get? coordinators coordinator)
)

;; Check if address has specific role
(define-read-only (check-role (address principal) (required-role uint))
  (if (is-eq address contract-owner)
    true
    (match (map-get? coordinators address)
      coord (and (get active coord) (>= (get role coord) required-role))
      false
    )
  )
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-shelters: (var-get total-shelters-registered),
    total-allocations: (var-get allocation-counter),
    total-occupants: (var-get total-occupants),
    total-supply-records: (var-get supply-record-counter)
  })
)

;; Get contract owner
(define-read-only (get-contract-owner)
  contract-owner
)

;; title: shelter-coordination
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

