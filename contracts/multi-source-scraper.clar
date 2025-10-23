;; Multi-Source Event Scraper Contract
;; Extracts events from Eventbrite, Meetup, Facebook, and venue websites

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-source (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-date (err u105))
(define-constant err-invalid-coordinates (err u106))

;; Event source types
(define-constant source-eventbrite u1)
(define-constant source-meetup u2)
(define-constant source-facebook u3)
(define-constant source-venue u4)

;; Data Variables
(define-data-var event-id-nonce uint u0)
(define-data-var total-events uint u0)

;; Data Maps
(define-map events
  { event-id: uint }
  {
    title: (string-ascii 200),
    description: (string-utf8 500),
    organizer: principal,
    location-name: (string-ascii 100),
    latitude: int,
    longitude: int,
    start-date: uint,
    end-date: uint,
    source: uint,
    source-url: (string-ascii 200),
    category: (string-ascii 50),
    capacity: uint,
    attendees: uint,
    price: uint,
    is-active: bool,
    created-at: uint
  }
)

(define-map event-organizers
  { organizer: principal }
  { event-count: uint, reputation-score: uint }
)

(define-map authorized-scrapers
  { scraper: principal }
  { is-authorized: bool, events-scraped: uint }
)

(define-map event-by-source
  { source: uint, source-event-id: (string-ascii 100) }
  { event-id: uint }
)

(define-map event-attendees
  { event-id: uint, attendee: principal }
  { registered-at: uint, checked-in: bool }
)

;; Private Functions
(define-private (is-valid-source (source uint))
  (or 
    (is-eq source source-eventbrite)
    (or (is-eq source source-meetup)
      (or (is-eq source source-facebook)
        (is-eq source source-venue)))))

(define-private (is-valid-date (start uint) (end uint))
  (and (> start u0) (>= end start)))

(define-private (is-valid-coordinates (lat int) (lon int))
  (and 
    (and (>= lat -90000000) (<= lat 90000000))
    (and (>= lon -180000000) (<= lon 180000000))))

;; Read-only Functions
(define-read-only (get-event (event-id uint))
  (map-get? events { event-id: event-id }))

(define-read-only (get-total-events)
  (var-get total-events))

(define-read-only (get-organizer-info (organizer principal))
  (map-get? event-organizers { organizer: organizer }))

(define-read-only (is-scraper-authorized (scraper principal))
  (default-to false 
    (get is-authorized 
      (map-get? authorized-scrapers { scraper: scraper }))))

(define-read-only (get-event-by-source (source uint) (source-event-id (string-ascii 100)))
  (map-get? event-by-source { source: source, source-event-id: source-event-id }))

(define-read-only (is-attendee-registered (event-id uint) (attendee principal))
  (is-some (map-get? event-attendees { event-id: event-id, attendee: attendee })))

(define-read-only (get-attendee-info (event-id uint) (attendee principal))
  (map-get? event-attendees { event-id: event-id, attendee: attendee }))

;; Public Functions
(define-public (authorize-scraper (scraper principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-scrapers 
      { scraper: scraper }
      { is-authorized: true, events-scraped: u0 }))))

(define-public (revoke-scraper (scraper principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-scrapers 
      { scraper: scraper }
      { is-authorized: false, events-scraped: u0 }))))

(define-public (add-event 
  (title (string-ascii 200))
  (description (string-utf8 500))
  (location-name (string-ascii 100))
  (latitude int)
  (longitude int)
  (start-date uint)
  (end-date uint)
  (source uint)
  (source-url (string-ascii 200))
  (source-event-id (string-ascii 100))
  (category (string-ascii 50))
  (capacity uint)
  (price uint))
  (let
    (
      (new-event-id (+ (var-get event-id-nonce) u1))
      (organizer tx-sender)
    )
    ;; Validations
    (asserts! (is-valid-source source) err-invalid-source)
    (asserts! (is-valid-date start-date end-date) err-invalid-date)
    (asserts! (is-valid-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (is-none (get-event-by-source source source-event-id)) err-already-exists)
    
    ;; Create event
    (map-set events
      { event-id: new-event-id }
      {
        title: title,
        description: description,
        organizer: organizer,
        location-name: location-name,
        latitude: latitude,
        longitude: longitude,
        start-date: start-date,
        end-date: end-date,
        source: source,
        source-url: source-url,
        category: category,
        capacity: capacity,
        attendees: u0,
        price: price,
        is-active: true,
        created-at: stacks-block-height
      })
    
    ;; Map source event ID to internal event ID
    (map-set event-by-source
      { source: source, source-event-id: source-event-id }
      { event-id: new-event-id })
    
    ;; Update organizer info
    (match (map-get? event-organizers { organizer: organizer })
      organizer-data (map-set event-organizers
        { organizer: organizer }
        { 
          event-count: (+ (get event-count organizer-data) u1),
          reputation-score: (get reputation-score organizer-data)
        })
      (map-set event-organizers
        { organizer: organizer }
        { event-count: u1, reputation-score: u100 }))
    
    ;; Update scraper stats if applicable
    (match (map-get? authorized-scrapers { scraper: tx-sender })
      scraper-data (if (get is-authorized scraper-data)
        (map-set authorized-scrapers
          { scraper: tx-sender }
          { 
            is-authorized: true,
            events-scraped: (+ (get events-scraped scraper-data) u1)
          })
        true)
      true)
    
    ;; Update counters
    (var-set event-id-nonce new-event-id)
    (var-set total-events (+ (var-get total-events) u1))
    
    (ok new-event-id)))

(define-public (update-event-status (event-id uint) (is-active bool))
  (let
    ((event-data (unwrap! (get-event event-id) err-not-found)))
    (asserts! (is-eq tx-sender (get organizer event-data)) err-unauthorized)
    (ok (map-set events
      { event-id: event-id }
      (merge event-data { is-active: is-active })))))

(define-public (register-attendee (event-id uint))
  (let
    ((event-data (unwrap! (get-event event-id) err-not-found)))
    (asserts! (get is-active event-data) (err u107))
    (asserts! (< (get attendees event-data) (get capacity event-data)) (err u108))
    (asserts! (not (is-attendee-registered event-id tx-sender)) err-already-exists)
    
    ;; Register attendee
    (map-set event-attendees
      { event-id: event-id, attendee: tx-sender }
      { registered-at: stacks-block-height, checked-in: false })
    
    ;; Update attendee count
    (ok (map-set events
      { event-id: event-id }
      (merge event-data { attendees: (+ (get attendees event-data) u1) })))))

(define-public (check-in-attendee (event-id uint))
  (let
    (
      (event-data (unwrap! (get-event event-id) err-not-found))
      (attendee-data (unwrap! (get-attendee-info event-id tx-sender) err-not-found))
    )
    (asserts! (get is-active event-data) (err u107))
    (ok (map-set event-attendees
      { event-id: event-id, attendee: tx-sender }
      (merge attendee-data { checked-in: true })))))

(define-public (update-reputation (organizer principal) (score-change int))
  (let
    ((organizer-data (unwrap! (get-organizer-info organizer) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set event-organizers
      { organizer: organizer }
      (merge organizer-data 
        { reputation-score: (if (> score-change 0)
          (+ (get reputation-score organizer-data) (to-uint score-change))
          (if (> (get reputation-score organizer-data) (to-uint (* score-change -1)))
            (- (get reputation-score organizer-data) (to-uint (* score-change -1)))
            u0)) })))))

;; title: multi-source-scraper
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

