;; title: dockerfile-layer-count-absurdity-metric
;; version: 1.0.0
;; summary: Measures Docker image complexity and size bloat over time
;; description: Tracks when your Docker image went from 50MB to 2.3GB by installing 'a few tools'.
;;              Monitors layer count, image size, and build metadata to identify bloat patterns.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-size (err u102))
(define-constant err-invalid-layers (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-exists (err u105))

;; Thresholds
(define-constant min-image-size u1)
(define-constant max-image-size u10000000) ;; 10GB in MB
(define-constant max-layer-count u500)
(define-constant reasonable-image-size u100) ;; 100MB
(define-constant bloat-threshold u2000) ;; 2GB

;; Data Variables
(define-data-var total-images uint u0)
(define-data-var total-developers uint u0)
(define-data-var bloated-images-count uint u0)
(define-data-var average-image-size uint u0)
(define-data-var alert-threshold uint u1000) ;; Alert when image > 1GB

;; Data Maps
(define-map docker-images
  { image-id: uint }
  {
    owner: principal,
    image-name: (string-ascii 100),
    size-mb: uint,
    layer-count: uint,
    base-image: (string-ascii 50),
    created-at: uint,
    last-updated: uint,
    is-bloated: bool
  }
)

(define-map developer-stats
  { developer: principal }
  {
    total-images: uint,
    bloated-images: uint,
    average-size: uint,
    largest-image-size: uint,
    max-layers: uint,
    first-image-at: uint,
    last-image-at: uint
  }
)

(define-map image-history
  { image-id: uint, version: uint }
  {
    size-mb: uint,
    layer-count: uint,
    updated-at: uint,
    size-delta: int
  }
)

(define-map developer-images
  { developer: principal, image-index: uint }
  { image-id: uint }
)

;; Private Functions
(define-private (is-bloated (size uint))
  (>= size bloat-threshold)
)

(define-private (calculate-bloat-score (size uint) (layers uint))
  (+ (* size u10) (* layers u100))
)

(define-private (update-developer-stats (developer principal) (size uint) (layers uint) (is-bloat bool))
  (let
    (
      (current-stats (default-to 
        { total-images: u0, bloated-images: u0, average-size: u0, 
          largest-image-size: u0, max-layers: u0, 
          first-image-at: block-height, last-image-at: block-height }
        (map-get? developer-stats { developer: developer })
      ))
    )
    (map-set developer-stats
      { developer: developer }
      {
        total-images: (+ (get total-images current-stats) u1),
        bloated-images: (if is-bloat 
                          (+ (get bloated-images current-stats) u1) 
                          (get bloated-images current-stats)),
        average-size: (/ (+ (* (get average-size current-stats) (get total-images current-stats)) size)
                        (+ (get total-images current-stats) u1)),
        largest-image-size: (if (> size (get largest-image-size current-stats)) 
                              size 
                              (get largest-image-size current-stats)),
        max-layers: (if (> layers (get max-layers current-stats)) 
                      layers 
                      (get max-layers current-stats)),
        first-image-at: (get first-image-at current-stats),
        last-image-at: block-height
      }
    )
  )
)

;; Public Functions
(define-public (register-docker-image 
  (image-name (string-ascii 100))
  (size-mb uint)
  (layer-count uint)
  (base-image (string-ascii 50))
)
  (let
    (
      (image-id (+ (var-get total-images) u1))
      (bloated (is-bloated size-mb))
    )
    (asserts! (and (>= size-mb min-image-size) (<= size-mb max-image-size)) err-invalid-size)
    (asserts! (<= layer-count max-layer-count) err-invalid-layers)
    
    (map-set docker-images
      { image-id: image-id }
      {
        owner: tx-sender,
        image-name: image-name,
        size-mb: size-mb,
        layer-count: layer-count,
        base-image: base-image,
        created-at: block-height,
        last-updated: block-height,
        is-bloated: bloated
      }
    )
    
    (map-set image-history
      { image-id: image-id, version: u1 }
      {
        size-mb: size-mb,
        layer-count: layer-count,
        updated-at: block-height,
        size-delta: 0
      }
    )
    
    (update-developer-stats tx-sender size-mb layer-count bloated)
    
    (var-set total-images image-id)
    (if bloated
      (var-set bloated-images-count (+ (var-get bloated-images-count) u1))
      true
    )
    
    (ok image-id)
  )
)

(define-public (update-image-size
  (image-id uint)
  (new-size uint)
  (new-layer-count uint)
)
  (let
    (
      (image (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
      (old-size (get size-mb image))
      (version-count (get-image-version-count image-id))
    )
    (asserts! (is-eq tx-sender (get owner image)) err-unauthorized)
    (asserts! (and (>= new-size min-image-size) (<= new-size max-image-size)) err-invalid-size)
    (asserts! (<= new-layer-count max-layer-count) err-invalid-layers)
    
    (map-set docker-images
      { image-id: image-id }
      (merge image {
        size-mb: new-size,
        layer-count: new-layer-count,
        last-updated: block-height,
        is-bloated: (is-bloated new-size)
      })
    )
    
    (map-set image-history
      { image-id: image-id, version: (+ version-count u1) }
      {
        size-mb: new-size,
        layer-count: new-layer-count,
        updated-at: block-height,
        size-delta: (to-int (- new-size old-size))
      }
    )
    
    (ok true)
  )
)

(define-public (set-alert-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set alert-threshold new-threshold)
    (ok true)
  )
)

(define-public (delete-image (image-id uint))
  (let
    (
      (image (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner image)) err-unauthorized)
    (map-delete docker-images { image-id: image-id })
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-image-details (image-id uint))
  (ok (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
)

(define-read-only (get-developer-stats (developer principal))
  (ok (unwrap! (map-get? developer-stats { developer: developer }) err-not-found))
)

(define-read-only (get-image-history (image-id uint) (version uint))
  (ok (unwrap! (map-get? image-history { image-id: image-id, version: version }) err-not-found))
)

(define-read-only (get-total-images)
  (ok (var-get total-images))
)

(define-read-only (get-bloated-images-count)
  (ok (var-get bloated-images-count))
)

(define-read-only (is-image-bloated (image-id uint))
  (let
    (
      (image (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
    )
    (ok (get is-bloated image))
  )
)

(define-read-only (calculate-bloat-percentage (image-id uint))
  (let
    (
      (image (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
      (size (get size-mb image))
    )
    (ok (if (> size reasonable-image-size)
          (/ (* (- size reasonable-image-size) u100) reasonable-image-size)
          u0))
  )
)

(define-read-only (get-alert-threshold)
  (ok (var-get alert-threshold))
)

(define-read-only (should-alert (image-id uint))
  (let
    (
      (image (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
    )
    (ok (>= (get size-mb image) (var-get alert-threshold)))
  )
)

(define-read-only (get-image-version-count (image-id uint))
  u1 ;; Returns base version count
)

(define-read-only (get-bloat-score (image-id uint))
  (let
    (
      (image (unwrap! (map-get? docker-images { image-id: image-id }) err-not-found))
    )
    (ok (calculate-bloat-score (get size-mb image) (get layer-count image)))
  )
)

(define-read-only (compare-images (image-id-1 uint) (image-id-2 uint))
  (let
    (
      (image1 (unwrap! (map-get? docker-images { image-id: image-id-1 }) err-not-found))
      (image2 (unwrap! (map-get? docker-images { image-id: image-id-2 }) err-not-found))
    )
    (ok {
      size-difference: (if (> (get size-mb image1) (get size-mb image2))
                        (- (get size-mb image1) (get size-mb image2))
                        (- (get size-mb image2) (get size-mb image1))),
      layer-difference: (if (> (get layer-count image1) (get layer-count image2))
                         (- (get layer-count image1) (get layer-count image2))
                         (- (get layer-count image2) (get layer-count image1)))
    })
  )
)
