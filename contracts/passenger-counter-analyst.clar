;; Passenger Counter Data Analyst
;; A smart contract for analyzing bus boarding data, identifying ridership patterns,
;; assessing route performance, and recommending service adjustments

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_DATA (err u103))
(define-constant ERR_INVALID_COUNT (err u104))
(define-constant ERR_INVALID_ROUTE (err u105))

;; Recommendation types
(define-constant REC_INCREASE_FREQUENCY u1)
(define-constant REC_DECREASE_FREQUENCY u2)
(define-constant REC_ADD_SERVICE u3)
(define-constant REC_REMOVE_SERVICE u4)
(define-constant REC_MODIFY_ROUTE u5)
(define-constant REC_NO_CHANGE u6)

;; Time period types
(define-constant PERIOD_MORNING_PEAK u1)
(define-constant PERIOD_MIDDAY u2)
(define-constant PERIOD_EVENING_PEAK u3)
(define-constant PERIOD_NIGHT u4)
(define-constant PERIOD_WEEKEND u5)

;; Data Variables
(define-data-var total-analysts uint u0)
(define-data-var total-routes uint u0)
(define-data-var total-boarding-records uint u0)
(define-data-var total-recommendations uint u0)

;; Data Maps

;; Authorized data analysts
(define-map analysts
  principal
  {
    active: bool,
    analyses-completed: uint,
    registered-at: uint,
    department: (string-ascii 100)
  }
)

;; Route information
(define-map routes
  uint ;; route-id
  {
    route-name: (string-ascii 100),
    active: bool,
    total-stops: uint,
    capacity: uint,
    created-by: principal,
    created-at: uint
  }
)

;; Boarding data records
(define-map boarding-data
  { route-id: uint, record-id: uint }
  {
    stop-id: uint,
    timestamp: uint,
    boarding-count: uint,
    alighting-count: uint,
    period-type: uint,
    recorded-by: principal,
    recorded-at: uint
  }
)

;; Route performance metrics
(define-map route-performance
  { route-id: uint, period: uint }
  {
    total-boardings: uint,
    total-alightings: uint,
    average-load: uint,
    peak-load: uint,
    capacity-utilization: uint,
    analyzed-by: principal,
    analyzed-at: uint
  }
)

;; Service recommendations
(define-map recommendations
  uint ;; recommendation-id
  {
    route-id: uint,
    recommendation-type: uint,
    description: (string-ascii 500),
    justification: (string-ascii 500),
    priority: uint,
    status: (string-ascii 50),
    analyst: principal,
    created-at: uint
  }
)

;; Ridership patterns
(define-map ridership-patterns
  { route-id: uint, pattern-id: uint }
  {
    pattern-type: (string-ascii 100),
    time-period: uint,
    average-ridership: uint,
    trend: (string-ascii 50),
    confidence: uint,
    identified-by: principal,
    identified-at: uint
  }
)

;; Route stop details
(define-map route-stops
  { route-id: uint, stop-id: uint }
  {
    stop-name: (string-ascii 100),
    location: (string-ascii 200),
    average-boardings: uint,
    ranking: uint,
    last-updated: uint
  }
)

;; Read-only functions

(define-read-only (get-analyst-info (analyst principal))
  (map-get? analysts analyst)
)

(define-read-only (get-route-info (route-id uint))
  (map-get? routes route-id)
)

(define-read-only (get-boarding-record (route-id uint) (record-id uint))
  (map-get? boarding-data { route-id: route-id, record-id: record-id })
)

(define-read-only (get-route-performance (route-id uint) (period uint))
  (map-get? route-performance { route-id: route-id, period: period })
)

(define-read-only (get-recommendation (recommendation-id uint))
  (map-get? recommendations recommendation-id)
)

(define-read-only (get-ridership-pattern (route-id uint) (pattern-id uint))
  (map-get? ridership-patterns { route-id: route-id, pattern-id: pattern-id })
)

(define-read-only (get-stop-details (route-id uint) (stop-id uint))
  (map-get? route-stops { route-id: route-id, stop-id: stop-id })
)

(define-read-only (get-total-analysts)
  (ok (var-get total-analysts))
)

(define-read-only (get-total-routes)
  (ok (var-get total-routes))
)

(define-read-only (get-total-boarding-records)
  (ok (var-get total-boarding-records))
)

(define-read-only (get-total-recommendations)
  (ok (var-get total-recommendations))
)

(define-read-only (is-analyst (address principal))
  (match (map-get? analysts address)
    analyst-info (ok (get active analyst-info))
    (ok false)
  )
)

(define-read-only (calculate-capacity-utilization (route-id uint) (period uint))
  (match (map-get? route-performance { route-id: route-id, period: period })
    performance
      (match (map-get? routes route-id)
        route-info
          (let
            (
              (capacity (get capacity route-info))
              (avg-load (get average-load performance))
            )
            (if (> capacity u0)
              (ok (/ (* avg-load u100) capacity))
              (ok u0)
            )
          )
        ERR_NOT_FOUND
      )
    ERR_NOT_FOUND
  )
)

;; Private functions

(define-private (is-valid-period (period uint))
  (or
    (is-eq period PERIOD_MORNING_PEAK)
    (or
      (is-eq period PERIOD_MIDDAY)
      (or
        (is-eq period PERIOD_EVENING_PEAK)
        (or
          (is-eq period PERIOD_NIGHT)
          (is-eq period PERIOD_WEEKEND)
        )
      )
    )
  )
)

(define-private (is-valid-recommendation-type (rec-type uint))
  (or
    (is-eq rec-type REC_INCREASE_FREQUENCY)
    (or
      (is-eq rec-type REC_DECREASE_FREQUENCY)
      (or
        (is-eq rec-type REC_ADD_SERVICE)
        (or
          (is-eq rec-type REC_REMOVE_SERVICE)
          (or
            (is-eq rec-type REC_MODIFY_ROUTE)
            (is-eq rec-type REC_NO_CHANGE)
          )
        )
      )
    )
  )
)

;; Public functions

;; Register a new analyst
(define-public (register-analyst (new-analyst principal) (department (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? analysts new-analyst)) ERR_ALREADY_EXISTS)
    (map-set analysts new-analyst {
      active: true,
      analyses-completed: u0,
      registered-at: block-height,
      department: department
    })
    (var-set total-analysts (+ (var-get total-analysts) u1))
    (ok true)
  )
)

;; Deactivate an analyst
(define-public (deactivate-analyst (analyst principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? analysts analyst)
      existing-analyst
        (begin
          (map-set analysts analyst
            (merge existing-analyst { active: false })
          )
          (ok true)
        )
      ERR_NOT_FOUND
    )
  )
)

;; Create a new route
(define-public (create-route
  (route-id uint)
  (route-name (string-ascii 100))
  (total-stops uint)
  (capacity uint)
)
  (let
    (
      (analyst-info (unwrap! (map-get? analysts tx-sender) ERR_UNAUTHORIZED))
    )
    (asserts! (get active analyst-info) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? routes route-id)) ERR_ALREADY_EXISTS)
    (asserts! (> capacity u0) ERR_INVALID_DATA)
    (asserts! (> total-stops u0) ERR_INVALID_DATA)
    
    (map-set routes route-id {
      route-name: route-name,
      active: true,
      total-stops: total-stops,
      capacity: capacity,
      created-by: tx-sender,
      created-at: block-height
    })
    (var-set total-routes (+ (var-get total-routes) u1))
    (ok true)
  )
)

;; Record boarding data
(define-public (record-boarding-data
  (route-id uint)
  (record-id uint)
  (stop-id uint)
  (timestamp uint)
  (boarding-count uint)
  (alighting-count uint)
  (period-type uint)
)
  (let
    (
      (analyst-info (unwrap! (map-get? analysts tx-sender) ERR_UNAUTHORIZED))
      (route-info (unwrap! (map-get? routes route-id) ERR_INVALID_ROUTE))
    )
    (asserts! (get active analyst-info) ERR_UNAUTHORIZED)
    (asserts! (get active route-info) ERR_INVALID_ROUTE)
    (asserts! (is-valid-period period-type) ERR_INVALID_DATA)
    (asserts! (<= stop-id (get total-stops route-info)) ERR_INVALID_DATA)
    
    (map-set boarding-data { route-id: route-id, record-id: record-id } {
      stop-id: stop-id,
      timestamp: timestamp,
      boarding-count: boarding-count,
      alighting-count: alighting-count,
      period-type: period-type,
      recorded-by: tx-sender,
      recorded-at: block-height
    })
    
    (var-set total-boarding-records (+ (var-get total-boarding-records) u1))
    (ok true)
  )
)

;; Analyze route performance
(define-public (analyze-route-performance
  (route-id uint)
  (period uint)
  (total-boardings uint)
  (total-alightings uint)
  (average-load uint)
  (peak-load uint)
  (capacity-utilization uint)
)
  (let
    (
      (analyst-info (unwrap! (map-get? analysts tx-sender) ERR_UNAUTHORIZED))
      (route-info (unwrap! (map-get? routes route-id) ERR_INVALID_ROUTE))
    )
    (asserts! (get active analyst-info) ERR_UNAUTHORIZED)
    (asserts! (get active route-info) ERR_INVALID_ROUTE)
    (asserts! (is-valid-period period) ERR_INVALID_DATA)
    (asserts! (<= capacity-utilization u100) ERR_INVALID_DATA)
    
    (map-set route-performance { route-id: route-id, period: period } {
      total-boardings: total-boardings,
      total-alightings: total-alightings,
      average-load: average-load,
      peak-load: peak-load,
      capacity-utilization: capacity-utilization,
      analyzed-by: tx-sender,
      analyzed-at: block-height
    })
    
    (map-set analysts tx-sender
      (merge analyst-info {
        analyses-completed: (+ (get analyses-completed analyst-info) u1)
      })
    )
    (ok true)
  )
)

;; Generate service recommendation
(define-public (generate-recommendation
  (recommendation-id uint)
  (route-id uint)
  (rec-type uint)
  (description (string-ascii 500))
  (justification (string-ascii 500))
  (priority uint)
)
  (let
    (
      (analyst-info (unwrap! (map-get? analysts tx-sender) ERR_UNAUTHORIZED))
      (route-info (unwrap! (map-get? routes route-id) ERR_INVALID_ROUTE))
    )
    (asserts! (get active analyst-info) ERR_UNAUTHORIZED)
    (asserts! (get active route-info) ERR_INVALID_ROUTE)
    (asserts! (is-valid-recommendation-type rec-type) ERR_INVALID_DATA)
    (asserts! (is-none (map-get? recommendations recommendation-id)) ERR_ALREADY_EXISTS)
    (asserts! (<= priority u10) ERR_INVALID_DATA)
    
    (map-set recommendations recommendation-id {
      route-id: route-id,
      recommendation-type: rec-type,
      description: description,
      justification: justification,
      priority: priority,
      status: "pending",
      analyst: tx-sender,
      created-at: block-height
    })
    
    (var-set total-recommendations (+ (var-get total-recommendations) u1))
    (ok true)
  )
)

;; Update recommendation status
(define-public (update-recommendation-status
  (recommendation-id uint)
  (new-status (string-ascii 50))
)
  (let
    (
      (recommendation (unwrap! (map-get? recommendations recommendation-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set recommendations recommendation-id
      (merge recommendation { status: new-status })
    )
    (ok true)
  )
)

;; Identify ridership pattern
(define-public (identify-pattern
  (route-id uint)
  (pattern-id uint)
  (pattern-type (string-ascii 100))
  (time-period uint)
  (avg-ridership uint)
  (trend (string-ascii 50))
  (confidence uint)
)
  (let
    (
      (analyst-info (unwrap! (map-get? analysts tx-sender) ERR_UNAUTHORIZED))
      (route-info (unwrap! (map-get? routes route-id) ERR_INVALID_ROUTE))
    )
    (asserts! (get active analyst-info) ERR_UNAUTHORIZED)
    (asserts! (get active route-info) ERR_INVALID_ROUTE)
    (asserts! (is-valid-period time-period) ERR_INVALID_DATA)
    (asserts! (<= confidence u100) ERR_INVALID_DATA)
    
    (map-set ridership-patterns { route-id: route-id, pattern-id: pattern-id } {
      pattern-type: pattern-type,
      time-period: time-period,
      average-ridership: avg-ridership,
      trend: trend,
      confidence: confidence,
      identified-by: tx-sender,
      identified-at: block-height
    })
    (ok true)
  )
)

;; Update route stop information
(define-public (update-stop-info
  (route-id uint)
  (stop-id uint)
  (stop-name (string-ascii 100))
  (location (string-ascii 200))
  (avg-boardings uint)
  (ranking uint)
)
  (let
    (
      (analyst-info (unwrap! (map-get? analysts tx-sender) ERR_UNAUTHORIZED))
      (route-info (unwrap! (map-get? routes route-id) ERR_INVALID_ROUTE))
    )
    (asserts! (get active analyst-info) ERR_UNAUTHORIZED)
    (asserts! (get active route-info) ERR_INVALID_ROUTE)
    (asserts! (<= stop-id (get total-stops route-info)) ERR_INVALID_DATA)
    
    (map-set route-stops { route-id: route-id, stop-id: stop-id } {
      stop-name: stop-name,
      location: location,
      average-boardings: avg-boardings,
      ranking: ranking,
      last-updated: block-height
    })
    (ok true)
  )
)

;; Toggle route active status
(define-public (toggle-route-status (route-id uint))
  (let
    (
      (route-info (unwrap! (map-get? routes route-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set routes route-id
      (merge route-info { active: (not (get active route-info)) })
    )
    (ok true)
  )
)

;; Initialize contract owner as first analyst
(begin
  (map-set analysts CONTRACT_OWNER {
    active: true,
    analyses-completed: u0,
    registered-at: block-height,
    department: "Administration"
  })
  (var-set total-analysts u1)
)


;; title: passenger-counter-analyst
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

