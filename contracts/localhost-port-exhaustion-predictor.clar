;; title: localhost-port-exhaustion-predictor
;; version: 1.0.0
;; summary: Predicts localhost resource exhaustion from microservices proliferation
;; description: Counts microservices running locally that crash your laptop fans into jet engine mode.
;;              Monitors port allocation, service count, and predicts system resource exhaustion.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-port (err u202))
(define-constant err-port-in-use (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-service-limit (err u205))
(define-constant err-invalid-memory (err u206))

;; Port range constants
(define-constant min-port u1024)
(define-constant max-port u65535)
(define-constant danger-zone-services u10)
(define-constant critical-services u20)
(define-constant max-services-per-dev u50)

;; Resource thresholds
(define-constant low-memory-threshold u512) ;; MB
(define-constant high-memory-threshold u4096) ;; MB
(define-constant cpu-warning-threshold u70) ;; percentage

;; Data Variables
(define-data-var total-services uint u0)
(define-data-var active-services uint u0)
(define-data-var total-developers uint u0)
(define-data-var ports-allocated uint u0)
(define-data-var system-overload-count uint u0)
(define-data-var fan-speed-alerts uint u0)

;; Data Maps
(define-map microservices
  { service-id: uint }
  {
    owner: principal,
    service-name: (string-ascii 100),
    port: uint,
    memory-mb: uint,
    cpu-percent: uint,
    is-active: bool,
    started-at: uint,
    last-health-check: uint,
    restart-count: uint
  }
)

(define-map port-registry
  { port: uint }
  {
    service-id: uint,
    owner: principal,
    allocated-at: uint
  }
)

(define-map developer-services
  { developer: principal }
  {
    total-services: uint,
    active-services: uint,
    total-memory-mb: uint,
    total-cpu-percent: uint,
    ports-used: uint,
    overload-incidents: uint,
    fan-warnings: uint,
    first-service-at: uint
  }
)

(define-map service-dependencies
  { service-id: uint, dependency-index: uint }
  { dependency-service-id: uint }
)

(define-map system-health-log
  { timestamp: uint, developer: principal }
  {
    active-services: uint,
    total-memory: uint,
    total-cpu: uint,
    is-overloaded: bool
  }
)

;; Private Functions
(define-private (is-port-valid (port uint))
  (and (>= port min-port) (<= port max-port))
)

(define-private (is-overloaded (service-count uint) (memory uint))
  (or 
    (>= service-count danger-zone-services)
    (>= memory high-memory-threshold)
  )
)

(define-private (calculate-fan-speed-score (services uint) (memory uint) (cpu uint))
  (+ (* services u100) (* memory u2) (* cpu u50))
)

(define-private (should-trigger-fan-alert (score uint))
  (>= score u5000)
)

(define-private (update-developer-metrics 
  (developer principal) 
  (memory uint) 
  (cpu uint) 
  (is-overload bool)
)
  (let
    (
      (current-stats (default-to
        { total-services: u0, active-services: u0, total-memory-mb: u0,
          total-cpu-percent: u0, ports-used: u0, overload-incidents: u0,
          fan-warnings: u0, first-service-at: block-height }
        (map-get? developer-services { developer: developer })
      ))
    )
    (map-set developer-services
      { developer: developer }
      {
        total-services: (+ (get total-services current-stats) u1),
        active-services: (+ (get active-services current-stats) u1),
        total-memory-mb: (+ (get total-memory-mb current-stats) memory),
        total-cpu-percent: (+ (get total-cpu-percent current-stats) cpu),
        ports-used: (+ (get ports-used current-stats) u1),
        overload-incidents: (if is-overload
                             (+ (get overload-incidents current-stats) u1)
                             (get overload-incidents current-stats)),
        fan-warnings: (get fan-warnings current-stats),
        first-service-at: (get first-service-at current-stats)
      }
    )
  )
)

;; Public Functions
(define-public (register-microservice
  (service-name (string-ascii 100))
  (port uint)
  (memory-mb uint)
  (cpu-percent uint)
)
  (let
    (
      (service-id (+ (var-get total-services) u1))
      (dev-stats (default-to
        { total-services: u0, active-services: u0, total-memory-mb: u0,
          total-cpu-percent: u0, ports-used: u0, overload-incidents: u0,
          fan-warnings: u0, first-service-at: block-height }
        (map-get? developer-services { developer: tx-sender })
      ))
    )
    (asserts! (is-port-valid port) err-invalid-port)
    (asserts! (is-none (map-get? port-registry { port: port })) err-port-in-use)
    (asserts! (<= memory-mb high-memory-threshold) err-invalid-memory)
    (asserts! (< (get active-services dev-stats) max-services-per-dev) err-service-limit)
    
    (map-set microservices
      { service-id: service-id }
      {
        owner: tx-sender,
        service-name: service-name,
        port: port,
        memory-mb: memory-mb,
        cpu-percent: cpu-percent,
        is-active: true,
        started-at: block-height,
        last-health-check: block-height,
        restart-count: u0
      }
    )
    
    (map-set port-registry
      { port: port }
      {
        service-id: service-id,
        owner: tx-sender,
        allocated-at: block-height
      }
    )
    
    (let
      (
        (is-overload (is-overloaded 
                      (+ (get active-services dev-stats) u1)
                      (+ (get total-memory-mb dev-stats) memory-mb)))
      )
      (update-developer-metrics tx-sender memory-mb cpu-percent is-overload)
      
      (if is-overload
        (var-set system-overload-count (+ (var-get system-overload-count) u1))
        true
      )
    )
    
    (var-set total-services service-id)
    (var-set active-services (+ (var-get active-services) u1))
    (var-set ports-allocated (+ (var-get ports-allocated) u1))
    
    (ok service-id)
  )
)

(define-public (stop-microservice (service-id uint))
  (let
    (
      (service (unwrap! (map-get? microservices { service-id: service-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner service)) err-unauthorized)
    (asserts! (get is-active service) err-not-found)
    
    (map-set microservices
      { service-id: service-id }
      (merge service { is-active: false, last-health-check: block-height })
    )
    
    (map-delete port-registry { port: (get port service) })
    
    (var-set active-services (- (var-get active-services) u1))
    (ok true)
  )
)

(define-public (restart-microservice (service-id uint))
  (let
    (
      (service (unwrap! (map-get? microservices { service-id: service-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner service)) err-unauthorized)
    
    (map-set microservices
      { service-id: service-id }
      (merge service {
        is-active: true,
        last-health-check: block-height,
        restart-count: (+ (get restart-count service) u1)
      })
    )
    
    (if (not (get is-active service))
      (var-set active-services (+ (var-get active-services) u1))
      true
    )
    
    (ok true)
  )
)

(define-public (update-resource-usage
  (service-id uint)
  (new-memory uint)
  (new-cpu uint)
)
  (let
    (
      (service (unwrap! (map-get? microservices { service-id: service-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner service)) err-unauthorized)
    (asserts! (<= new-memory high-memory-threshold) err-invalid-memory)
    
    (map-set microservices
      { service-id: service-id }
      (merge service {
        memory-mb: new-memory,
        cpu-percent: new-cpu,
        last-health-check: block-height
      })
    )
    
    (ok true)
  )
)

(define-public (record-health-check (service-id uint))
  (let
    (
      (service (unwrap! (map-get? microservices { service-id: service-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner service)) err-unauthorized)
    
    (map-set microservices
      { service-id: service-id }
      (merge service { last-health-check: block-height })
    )
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-service-details (service-id uint))
  (ok (unwrap! (map-get? microservices { service-id: service-id }) err-not-found))
)

(define-read-only (get-developer-stats (developer principal))
  (ok (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
)

(define-read-only (is-port-available (port uint))
  (ok (and (is-port-valid port) (is-none (map-get? port-registry { port: port }))))
)

(define-read-only (get-port-owner (port uint))
  (ok (unwrap! (map-get? port-registry { port: port }) err-not-found))
)

(define-read-only (get-total-active-services)
  (ok (var-get active-services))
)

(define-read-only (get-system-overload-count)
  (ok (var-get system-overload-count))
)

(define-read-only (predict-exhaustion (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
      (active (get active-services stats))
      (memory (get total-memory-mb stats))
    )
    (ok {
      is-danger-zone: (>= active danger-zone-services),
      is-critical: (>= active critical-services),
      services-until-danger: (if (< active danger-zone-services)
                               (- danger-zone-services active)
                               u0),
      memory-usage-percent: (/ (* memory u100) high-memory-threshold)
    })
  )
)

(define-read-only (calculate-fan-speed (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
    )
    (ok (calculate-fan-speed-score 
          (get active-services stats)
          (get total-memory-mb stats)
          (get total-cpu-percent stats)))
  )
)

(define-read-only (should-laptop-fans-alert (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
      (score (calculate-fan-speed-score 
               (get active-services stats)
               (get total-memory-mb stats)
               (get total-cpu-percent stats)))
    )
    (ok (should-trigger-fan-alert score))
  )
)

(define-read-only (get-resource-utilization (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
    )
    (ok {
      total-memory: (get total-memory-mb stats),
      total-cpu: (get total-cpu-percent stats),
      active-services: (get active-services stats),
      ports-used: (get ports-used stats)
    })
  )
)

(define-read-only (is-system-overloaded (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
    )
    (ok (is-overloaded 
          (get active-services stats) 
          (get total-memory-mb stats)))
  )
)

(define-read-only (get-available-capacity (developer principal))
  (let
    (
      (stats (unwrap! (map-get? developer-services { developer: developer }) err-not-found))
    )
    (ok {
      services-remaining: (- max-services-per-dev (get active-services stats)),
      memory-remaining: (- high-memory-threshold (get total-memory-mb stats))
    })
  )
)

(define-read-only (compare-developers (dev1 principal) (dev2 principal))
  (let
    (
      (stats1 (unwrap! (map-get? developer-services { developer: dev1 }) err-not-found))
      (stats2 (unwrap! (map-get? developer-services { developer: dev2 }) err-not-found))
    )
    (ok {
      service-difference: (if (> (get active-services stats1) (get active-services stats2))
                           (- (get active-services stats1) (get active-services stats2))
                           (- (get active-services stats2) (get active-services stats1))),
      memory-difference: (if (> (get total-memory-mb stats1) (get total-memory-mb stats2))
                          (- (get total-memory-mb stats1) (get total-memory-mb stats2))
                          (- (get total-memory-mb stats2) (get total-memory-mb stats1)))
    })
  )
)
