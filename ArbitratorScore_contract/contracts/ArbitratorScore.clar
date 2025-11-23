;; title: ArbitratorScore
;; version: 1.0.0
;; summary: Arbitrator reputation oracle tracking dispute resolution performance
;; description: Tracks arbitrator impartiality, precedent consistency, and party satisfaction
;;              across blockchain arbitration cases to provide reputation scores.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-score (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-case-not-resolved (err u105))
(define-constant err-already-rated (err u106))
(define-constant err-not-party (err u107))

;; Score ranges (0-100)
(define-constant min-score u0)
(define-constant max-score u100)

;; data vars
(define-data-var next-case-id uint u1)
(define-data-var min-cases-for-rating uint u3) ;; Minimum cases before rating is considered reliable

;; data maps

;; Arbitrator profile and aggregate scores
(define-map arbitrators
  principal
  {
    total-cases: uint,
    resolved-cases: uint,
    avg-impartiality-score: uint,
    avg-precedent-score: uint,
    avg-satisfaction-score: uint,
    overall-score: uint,
    active: bool,
    registered-at: uint
  }
)

;; Individual arbitration case records
(define-map cases
  uint ;; case-id
  {
    arbitrator: principal,
    plaintiff: principal,
    defendant: principal,
    case-description: (string-ascii 256),
    resolved: bool,
    resolution-time: uint,
    created-at: uint
  }
)

;; Case ratings from parties
(define-map case-ratings
  { case-id: uint, rater: principal }
  {
    impartiality-score: uint,
    precedent-score: uint,
    satisfaction-score: uint,
    comments: (string-ascii 256),
    rated-at: uint
  }
)

;; Track which parties have rated which cases
(define-map party-ratings-submitted
  { case-id: uint, party: principal }
  bool
)

;; public functions

;; Register as an arbitrator
(define-public (register-arbitrator)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? arbitrators caller)) err-already-exists)
    (ok (map-set arbitrators caller {
      total-cases: u0,
      resolved-cases: u0,
      avg-impartiality-score: u0,
      avg-precedent-score: u0,
      avg-satisfaction-score: u0,
      overall-score: u0,
      active: true,
      registered-at: stacks-block-height
    }))
  )
)

;; Deactivate arbitrator status
(define-public (deactivate-arbitrator)
  (let
    (
      (caller tx-sender)
      (arbitrator-data (unwrap! (map-get? arbitrators caller) err-not-found))
    )
    (ok (map-set arbitrators caller (merge arbitrator-data { active: false })))
  )
)

;; Reactivate arbitrator status
(define-public (reactivate-arbitrator)
  (let
    (
      (caller tx-sender)
      (arbitrator-data (unwrap! (map-get? arbitrators caller) err-not-found))
    )
    (ok (map-set arbitrators caller (merge arbitrator-data { active: true })))
  )
)

;; Create a new arbitration case
(define-public (create-case
    (arbitrator principal)
    (plaintiff principal)
    (defendant principal)
    (description (string-ascii 256)))
  (let
    (
      (case-id (var-get next-case-id))
      (arbitrator-data (unwrap! (map-get? arbitrators arbitrator) err-not-found))
    )
    ;; Verify arbitrator is active
    (asserts! (get active arbitrator-data) err-unauthorized)

    ;; Create case
    (map-set cases case-id {
      arbitrator: arbitrator,
      plaintiff: plaintiff,
      defendant: defendant,
      case-description: description,
      resolved: false,
      resolution-time: u0,
      created-at: stacks-block-height
    })

    ;; Increment arbitrator's total cases
    (map-set arbitrators arbitrator
      (merge arbitrator-data { total-cases: (+ (get total-cases arbitrator-data) u1) }))

    ;; Increment case ID
    (var-set next-case-id (+ case-id u1))
    (ok case-id)
  )
)

;; Mark a case as resolved (only arbitrator can do this)
(define-public (resolve-case (case-id uint))
  (let
    (
      (case-data (unwrap! (map-get? cases case-id) err-not-found))
      (caller tx-sender)
    )
    ;; Only the assigned arbitrator can resolve
    (asserts! (is-eq caller (get arbitrator case-data)) err-unauthorized)
    (asserts! (not (get resolved case-data)) err-already-exists)

    (ok (map-set cases case-id
      (merge case-data {
        resolved: true,
        resolution-time: stacks-block-height
      })))
  )
)

;; Submit rating for a resolved case (only parties involved can rate)
(define-public (submit-rating
    (case-id uint)
    (impartiality uint)
    (precedent uint)
    (satisfaction uint)
    (comments (string-ascii 256)))
  (let
    (
      (case-data (unwrap! (map-get? cases case-id) err-not-found))
      (caller tx-sender)
      (is-plaintiff (is-eq caller (get plaintiff case-data)))
      (is-defendant (is-eq caller (get defendant case-data)))
    )
    ;; Verify caller is a party to the case
    (asserts! (or is-plaintiff is-defendant) err-not-party)

    ;; Verify case is resolved
    (asserts! (get resolved case-data) err-case-not-resolved)

    ;; Verify party hasn't already rated
    (asserts! (is-none (map-get? party-ratings-submitted { case-id: case-id, party: caller }))
      err-already-rated)

    ;; Validate scores
    (asserts! (and (<= impartiality max-score) (>= impartiality min-score)) err-invalid-score)
    (asserts! (and (<= precedent max-score) (>= precedent min-score)) err-invalid-score)
    (asserts! (and (<= satisfaction max-score) (>= satisfaction min-score)) err-invalid-score)

    ;; Record the rating
    (map-set case-ratings
      { case-id: case-id, rater: caller }
      {
        impartiality-score: impartiality,
        precedent-score: precedent,
        satisfaction-score: satisfaction,
        comments: comments,
        rated-at: stacks-block-height
      })

    ;; Mark that this party has rated
    (map-set party-ratings-submitted { case-id: case-id, party: caller } true)

    ;; Update arbitrator scores
    (try! (update-arbitrator-scores (get arbitrator case-data)))

    (ok true)
  )
)

;; Admin function to update minimum cases required for rating
(define-public (set-min-cases-for-rating (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set min-cases-for-rating new-min))
  )
)

;; read only functions

;; Get arbitrator profile and scores
(define-read-only (get-arbitrator (arbitrator principal))
  (ok (unwrap! (map-get? arbitrators arbitrator) err-not-found))
)

;; Get case details
(define-read-only (get-case (case-id uint))
  (ok (unwrap! (map-get? cases case-id) err-not-found))
)

;; Get case rating from a specific party
(define-read-only (get-case-rating (case-id uint) (rater principal))
  (ok (unwrap! (map-get? case-ratings { case-id: case-id, rater: rater }) err-not-found))
)

;; Check if a party has submitted a rating for a case
(define-read-only (has-party-rated (case-id uint) (party principal))
  (ok (default-to false (map-get? party-ratings-submitted { case-id: case-id, party: party })))
)

;; Get overall arbitrator score
(define-read-only (get-arbitrator-overall-score (arbitrator principal))
  (let
    (
      (arb-data (unwrap! (map-get? arbitrators arbitrator) err-not-found))
    )
    (ok (get overall-score arb-data))
  )
)

;; Check if arbitrator is active
(define-read-only (is-arbitrator-active (arbitrator principal))
  (let
    (
      (arb-data (unwrap! (map-get? arbitrators arbitrator) err-not-found))
    )
    (ok (get active arb-data))
  )
)

;; Get current case ID counter
(define-read-only (get-next-case-id)
  (ok (var-get next-case-id))
)

;; Get minimum cases threshold
(define-read-only (get-min-cases-threshold)
  (ok (var-get min-cases-for-rating))
)

;; private functions

;; Calculate and update arbitrator's aggregate scores
(define-private (update-arbitrator-scores (arbitrator principal))
  (let
    (
      (arb-data (unwrap! (map-get? arbitrators arbitrator) err-not-found))
      (scores (calculate-arbitrator-aggregate-scores arbitrator))
    )
    (ok (map-set arbitrators arbitrator
      (merge arb-data {
        avg-impartiality-score: (get impartiality scores),
        avg-precedent-score: (get precedent scores),
        avg-satisfaction-score: (get satisfaction scores),
        overall-score: (get overall scores),
        resolved-cases: (get resolved-count scores)
      })))
  )
)

;; Calculate aggregate scores by iterating through all ratings
(define-private (calculate-arbitrator-aggregate-scores (arbitrator principal))
  (let
    (
      (case-count (var-get next-case-id))
      (aggregate (fold check-and-aggregate-case-scores
        (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
              u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
              u41 u42 u43 u44 u45 u46 u47 u48 u49 u50 u51 u52 u53 u54 u55 u56 u57 u58 u59 u60
              u61 u62 u63 u64 u65 u66 u67 u68 u69 u70 u71 u72 u73 u74 u75 u76 u77 u78 u79 u80
              u81 u82 u83 u84 u85 u86 u87 u88 u89 u90 u91 u92 u93 u94 u95 u96 u97 u98 u99 u100)
        {
          target-arbitrator: arbitrator,
          total-impartiality: u0,
          total-precedent: u0,
          total-satisfaction: u0,
          rating-count: u0,
          resolved-count: u0
        }))
      (rating-count (get rating-count aggregate))
      (avg-impartiality (if (> rating-count u0) (/ (get total-impartiality aggregate) rating-count) u0))
      (avg-precedent (if (> rating-count u0) (/ (get total-precedent aggregate) rating-count) u0))
      (avg-satisfaction (if (> rating-count u0) (/ (get total-satisfaction aggregate) rating-count) u0))
      (overall (if (> rating-count u0)
        (/ (+ avg-impartiality avg-precedent avg-satisfaction) u3)
        u0))
    )
    {
      impartiality: avg-impartiality,
      precedent: avg-precedent,
      satisfaction: avg-satisfaction,
      overall: overall,
      resolved-count: (get resolved-count aggregate)
    }
  )
)

;; Fold helper to aggregate scores across cases
(define-private (check-and-aggregate-case-scores
    (case-id uint)
    (acc { target-arbitrator: principal, total-impartiality: uint, total-precedent: uint,
           total-satisfaction: uint, rating-count: uint, resolved-count: uint }))
  (let
    (
      (case-data (map-get? cases case-id))
    )
    (match case-data
      case-info
        (if (and
              (is-eq (get arbitrator case-info) (get target-arbitrator acc))
              (get resolved case-info))
          ;; This is a resolved case for our target arbitrator
          (let
            (
              (plaintiff-rating (map-get? case-ratings { case-id: case-id, rater: (get plaintiff case-info) }))
              (defendant-rating (map-get? case-ratings { case-id: case-id, rater: (get defendant case-info) }))
              (new-resolved (+ (get resolved-count acc) u1))
            )
            ;; Add plaintiff rating if exists
            (let
              (
                (acc-after-plaintiff (match plaintiff-rating
                  p-rating {
                    target-arbitrator: (get target-arbitrator acc),
                    total-impartiality: (+ (get total-impartiality acc) (get impartiality-score p-rating)),
                    total-precedent: (+ (get total-precedent acc) (get precedent-score p-rating)),
                    total-satisfaction: (+ (get total-satisfaction acc) (get satisfaction-score p-rating)),
                    rating-count: (+ (get rating-count acc) u1),
                    resolved-count: new-resolved
                  }
                  {
                    target-arbitrator: (get target-arbitrator acc),
                    total-impartiality: (get total-impartiality acc),
                    total-precedent: (get total-precedent acc),
                    total-satisfaction: (get total-satisfaction acc),
                    rating-count: (get rating-count acc),
                    resolved-count: new-resolved
                  }))
              )
              ;; Add defendant rating if exists
              (match defendant-rating
                d-rating {
                  target-arbitrator: (get target-arbitrator acc-after-plaintiff),
                  total-impartiality: (+ (get total-impartiality acc-after-plaintiff) (get impartiality-score d-rating)),
                  total-precedent: (+ (get total-precedent acc-after-plaintiff) (get precedent-score d-rating)),
                  total-satisfaction: (+ (get total-satisfaction acc-after-plaintiff) (get satisfaction-score d-rating)),
                  rating-count: (+ (get rating-count acc-after-plaintiff) u1),
                  resolved-count: (get resolved-count acc-after-plaintiff)
                }
                acc-after-plaintiff)
            )
          )
          ;; Not a resolved case for this arbitrator, return accumulator unchanged
          acc)
      ;; Case doesn't exist, return accumulator unchanged
      acc)
  )
)
