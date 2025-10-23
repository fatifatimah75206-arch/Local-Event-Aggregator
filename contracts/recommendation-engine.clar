;; Recommendation Engine Contract
;; Filter and rank events by user preferences, distance, and social connections

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-unauthorized (err u204))

;; Maximum values for preferences
(define-constant max-distance u100000) ;; 100km in meters
(define-constant max-categories u10)
(define-constant max-connections u100)

;; Scoring weights (out of 100)
(define-constant weight-category u40)
(define-constant weight-distance u30)
(define-constant weight-social u20)
(define-constant weight-rating u10)

;; Data Variables
(define-data-var total-users uint u0)
(define-data-var recommendation-count uint u0)

;; Data Maps
(define-map user-preferences
  { user: principal }
  {
    max-distance: uint,
    preferred-categories: (list 10 (string-ascii 50)),
    min-rating: uint,
    price-range-min: uint,
    price-range-max: uint,
    include-free: bool,
    created-at: uint,
    updated-at: uint
  }
)

(define-map social-connections
  { user: principal, connection: principal }
  { strength: uint, connected-at: uint }
)

(define-map user-connection-count
  { user: principal }
  { count: uint }
)

(define-map event-ratings
  { event-id: uint, rater: principal }
  { rating: uint, comment: (string-utf8 200), rated-at: uint }
)

(define-map event-rating-summary
  { event-id: uint }
  { total-ratings: uint, sum-ratings: uint, average-rating: uint }
)

(define-map user-event-interest
  { user: principal, event-id: uint }
  { interest-score: uint, viewed-at: uint, bookmarked: bool }
)

(define-map recommendation-history
  { user: principal, event-id: uint }
  { score: uint, recommended-at: uint, accepted: bool }
)

;; Private Functions
(define-private (is-valid-rating (rating uint))
  (and (>= rating u1) (<= rating u5)))

(define-private (is-valid-distance (distance uint))
  (<= distance max-distance))

(define-private (calculate-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
  ;; Simplified distance calculation (not exact haversine)
  (let
    (
      (dlat (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
      (dlon (if (> lon1 lon2) (- lon1 lon2) (- lon2 lon1)))
    )
    (to-uint (+ dlat dlon))))

(define-private (calculate-distance-score (distance uint) (max-dist uint))
  (if (<= distance max-dist)
    (if (is-eq max-dist u0)
      u100
      (- u100 (/ (* distance u100) max-dist)))
    u0))

(define-private (category-match-score (event-category (string-ascii 50)) (preferred-categories (list 10 (string-ascii 50))))
  (if (is-some (index-of preferred-categories event-category))
    u100
    u0))

;; Read-only Functions
(define-read-only (get-user-preferences (user principal))
  (map-get? user-preferences { user: user }))

(define-read-only (get-connection-strength (user principal) (connection principal))
  (map-get? social-connections { user: user, connection: connection }))

(define-read-only (get-user-connection-count (user principal))
  (default-to { count: u0 }
    (map-get? user-connection-count { user: user })))

(define-read-only (get-event-rating-summary (event-id uint))
  (map-get? event-rating-summary { event-id: event-id }))

(define-read-only (get-user-event-rating (event-id uint) (rater principal))
  (map-get? event-ratings { event-id: event-id, rater: rater }))

(define-read-only (get-event-average-rating (event-id uint))
  (match (get-event-rating-summary event-id)
    summary (ok (get average-rating summary))
    (err err-not-found)))

(define-read-only (get-user-interest (user principal) (event-id uint))
  (map-get? user-event-interest { user: user, event-id: event-id }))

(define-read-only (get-recommendation (user principal) (event-id uint))
  (map-get? recommendation-history { user: user, event-id: event-id }))

(define-read-only (has-user-preferences (user principal))
  (is-some (get-user-preferences user)))

;; Public Functions
(define-public (set-user-preferences
  (max-dist uint)
  (categories (list 10 (string-ascii 50)))
  (min-rating uint)
  (price-min uint)
  (price-max uint)
  (include-free bool))
  (begin
    (asserts! (is-valid-distance max-dist) err-invalid-input)
    (asserts! (is-valid-rating min-rating) err-invalid-input)
    (asserts! (<= price-min price-max) err-invalid-input)
    (asserts! (<= (len categories) max-categories) err-invalid-input)
    
    (match (get-user-preferences tx-sender)
      existing-prefs 
        (ok (map-set user-preferences
          { user: tx-sender }
          {
            max-distance: max-dist,
            preferred-categories: categories,
            min-rating: min-rating,
            price-range-min: price-min,
            price-range-max: price-max,
            include-free: include-free,
            created-at: (get created-at existing-prefs),
            updated-at: stacks-block-height
          }))
      (begin
        (var-set total-users (+ (var-get total-users) u1))
        (ok (map-set user-preferences
          { user: tx-sender }
          {
            max-distance: max-dist,
            preferred-categories: categories,
            min-rating: min-rating,
            price-range-min: price-min,
            price-range-max: price-max,
            include-free: include-free,
            created-at: stacks-block-height,
            updated-at: stacks-block-height
          }))))))

(define-public (add-social-connection (connection principal) (strength uint))
  (begin
    (asserts! (not (is-eq tx-sender connection)) err-invalid-input)
    (asserts! (and (>= strength u1) (<= strength u10)) err-invalid-input)
    (asserts! (is-none (get-connection-strength tx-sender connection)) err-already-exists)
    
    (map-set social-connections
      { user: tx-sender, connection: connection }
      { strength: strength, connected-at: stacks-block-height })
    
    (match (map-get? user-connection-count { user: tx-sender })
      count-data (map-set user-connection-count
        { user: tx-sender }
        { count: (+ (get count count-data) u1) })
      (map-set user-connection-count
        { user: tx-sender }
        { count: u1 }))
    
    (ok true)))

(define-public (remove-social-connection (connection principal))
  (begin
    (asserts! (is-some (get-connection-strength tx-sender connection)) err-not-found)
    
    (map-delete social-connections { user: tx-sender, connection: connection })
    
    (match (map-get? user-connection-count { user: tx-sender })
      count-data (ok (map-set user-connection-count
        { user: tx-sender }
        { count: (if (> (get count count-data) u0)
          (- (get count count-data) u1)
          u0) }))
      (ok false))))

(define-public (rate-event (event-id uint) (rating uint) (comment (string-utf8 200)))
  (begin
    (asserts! (is-valid-rating rating) err-invalid-input)
    (asserts! (is-none (get-user-event-rating event-id tx-sender)) err-already-exists)
    
    ;; Add rating
    (map-set event-ratings
      { event-id: event-id, rater: tx-sender }
      { rating: rating, comment: comment, rated-at: stacks-block-height })
    
    ;; Update summary
    (match (get-event-rating-summary event-id)
      summary
        (begin
          (map-set event-rating-summary
            { event-id: event-id }
            {
              total-ratings: (+ (get total-ratings summary) u1),
              sum-ratings: (+ (get sum-ratings summary) rating),
              average-rating: (/ (+ (get sum-ratings summary) rating) (+ (get total-ratings summary) u1))
            })
          (ok true))
      (begin
        (map-set event-rating-summary
          { event-id: event-id }
          {
            total-ratings: u1,
            sum-ratings: rating,
            average-rating: rating
          })
        (ok true)))))

(define-public (bookmark-event (event-id uint))
  (begin
    (match (get-user-interest tx-sender event-id)
      interest (ok (map-set user-event-interest
        { user: tx-sender, event-id: event-id }
        (merge interest { bookmarked: true })))
      (ok (map-set user-event-interest
        { user: tx-sender, event-id: event-id }
        { interest-score: u50, viewed-at: stacks-block-height, bookmarked: true })))))

(define-public (record-event-view (event-id uint))
  (begin
    (match (get-user-interest tx-sender event-id)
      interest (ok (map-set user-event-interest
        { user: tx-sender, event-id: event-id }
        (merge interest { 
          interest-score: (if (< (get interest-score interest) u100)
            (+ (get interest-score interest) u10)
            u100),
          viewed-at: stacks-block-height
        })))
      (ok (map-set user-event-interest
        { user: tx-sender, event-id: event-id }
        { interest-score: u10, viewed-at: stacks-block-height, bookmarked: false })))))

(define-public (save-recommendation (event-id uint) (score uint))
  (begin
    (asserts! (<= score u100) err-invalid-input)
    
    (var-set recommendation-count (+ (var-get recommendation-count) u1))
    
    (ok (map-set recommendation-history
      { user: tx-sender, event-id: event-id }
      { score: score, recommended-at: stacks-block-height, accepted: false }))))

(define-public (accept-recommendation (event-id uint))
  (let
    ((rec-data (unwrap! (get-recommendation tx-sender event-id) err-not-found)))
    (ok (map-set recommendation-history
      { user: tx-sender, event-id: event-id }
      (merge rec-data { accepted: true })))))

(define-public (calculate-recommendation-score
  (event-id uint)
  (event-category (string-ascii 50))
  (event-lat int)
  (event-lon int)
  (user-lat int)
  (user-lon int))
  (let
    (
      (prefs (unwrap! (get-user-preferences tx-sender) err-not-found))
      (distance (calculate-distance event-lat event-lon user-lat user-lon))
      (distance-score (calculate-distance-score distance (get max-distance prefs)))
      (category-score (category-match-score event-category (get preferred-categories prefs)))
      (rating-summary (default-to { total-ratings: u0, sum-ratings: u0, average-rating: u3 }
        (get-event-rating-summary event-id)))
      (rating-score (if (>= (get average-rating rating-summary) (get min-rating prefs))
        (* (get average-rating rating-summary) u20)
        u0))
      (social-score u50)
    )
    (ok (/ (+ 
      (* category-score weight-category)
      (* distance-score weight-distance)
      (* social-score weight-social)
      (* rating-score weight-rating)) u100))))

