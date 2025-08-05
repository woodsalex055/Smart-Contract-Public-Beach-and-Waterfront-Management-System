;; Coastal Erosion Tracking Contract
;; Monitors beach erosion and coordinates sand replenishment projects

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-INVALID-MEASUREMENT (err u501))
(define-constant ERR-LOCATION-NOT-FOUND (err u502))
(define-constant ERR-PROJECT-NOT-FOUND (err u503))
(define-constant ERR-INVALID-COORDINATES (err u504))
(define-constant ERR-INVALID-PROJECT-STATUS (err u505))

;; Data Variables
(define-data-var next-location-id uint u1)
(define-data-var next-measurement-id uint u1)
(define-data-var next-project-id uint u1)
(define-data-var critical-erosion-threshold uint u50)
(define-data-var moderate-erosion-threshold uint u25)

;; Data Maps
(define-map authorized-surveyors principal bool)
(define-map monitoring-locations
  { location-id: uint }
  {
    name: (string-ascii 50),
    latitude: uint,
    longitude: uint,
    baseline-measurement: uint,
    last-measurement-date: uint,
    erosion-risk-level: (string-ascii 15),
    infrastructure-nearby: bool,
    monitoring-frequency: uint,
    active: bool
  }
)

(define-map erosion-measurements
  { measurement-id: uint }
  {
    location-id: uint,
    surveyor: principal,
    measurement-date: uint,
    beach-width: uint,
    sand-volume: uint,
    erosion-rate: uint,
    weather-conditions: (string-ascii 30),
    wave-height: uint,
    tide-level: (string-ascii 10),
    measurement-method: (string-ascii 20)
  }
)

(define-map replenishment-projects
  { project-id: uint }
  {
    location-id: uint,
    project-name: (string-ascii 50),
    start-date: uint,
    planned-completion: uint,
    actual-completion: (optional uint),
    sand-volume-planned: uint,
    sand-volume-actual: uint,
    project-cost: uint,
    contractor: principal,
    status: (string-ascii 15),
    environmental-impact-assessed: bool
  }
)

(define-map environmental-assessments
  { project-id: uint }
  {
    assessment-date: uint,
    assessor: principal,
    wildlife-impact-score: uint,
    water-quality-impact: uint,
    vegetation-impact: uint,
    overall-rating: (string-ascii 15),
    mitigation-measures: (string-ascii 200),
    approved: bool
  }
)

(define-map infrastructure-impact
  { location-id: uint }
  {
    structures-at-risk: uint,
    estimated-damage-cost: uint,
    protection-measures: (string-ascii 100),
    priority-level: uint,
    last-assessment: uint
  }
)

;; Authorization Functions
(define-public (add-authorized-surveyor (surveyor principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-surveyors surveyor true))
  )
)

(define-public (remove-authorized-surveyor (surveyor principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-delete authorized-surveyors surveyor))
  )
)

;; Location Management
(define-public (add-monitoring-location
  (name (string-ascii 50))
  (latitude uint)
  (longitude uint)
  (baseline-measurement uint)
  (infrastructure-nearby bool)
  (monitoring-frequency uint))
  (let
    (
      (location-id (var-get next-location-id))
    )
    (begin
      (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
      (asserts! (and (> latitude u0) (> longitude u0)) ERR-INVALID-COORDINATES)
      (asserts! (> baseline-measurement u0) ERR-INVALID-MEASUREMENT)
      (asserts! (and (>= monitoring-frequency u1) (<= monitoring-frequency u365)) ERR-INVALID-MEASUREMENT)

      (map-set monitoring-locations
        { location-id: location-id }
        {
          name: name,
          latitude: latitude,
          longitude: longitude,
          baseline-measurement: baseline-measurement,
          last-measurement-date: u0,
          erosion-risk-level: "LOW",
          infrastructure-nearby: infrastructure-nearby,
          monitoring-frequency: monitoring-frequency,
          active: true
        }
      )

      (var-set next-location-id (+ location-id u1))
      (ok location-id)
    )
  )
)

(define-public (update-erosion-risk-level (location-id uint) (new-risk-level (string-ascii 15)))
  (begin
    (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
    (match (map-get? monitoring-locations { location-id: location-id })
      location-data (ok (map-set monitoring-locations
        { location-id: location-id }
        (merge location-data { erosion-risk-level: new-risk-level })
      ))
      ERR-LOCATION-NOT-FOUND
    )
  )
)

(define-public (deactivate-monitoring-location (location-id uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (match (map-get? monitoring-locations { location-id: location-id })
      location-data (ok (map-set monitoring-locations
        { location-id: location-id }
        (merge location-data { active: false })
      ))
      ERR-LOCATION-NOT-FOUND
    )
  )
)

;; Erosion Measurement Functions
(define-public (record-erosion-measurement
  (location-id uint)
  (beach-width uint)
  (sand-volume uint)
  (erosion-rate uint)
  (weather-conditions (string-ascii 30))
  (wave-height uint)
  (tide-level (string-ascii 10))
  (measurement-method (string-ascii 20)))
  (let
    (
      (measurement-id (var-get next-measurement-id))
      (location-info (map-get? monitoring-locations { location-id: location-id }))
    )
    (begin
      (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
      (asserts! (is-some location-info) ERR-LOCATION-NOT-FOUND)
      (asserts! (and (> beach-width u0) (> sand-volume u0)) ERR-INVALID-MEASUREMENT)

      ;; Record the measurement
      (map-set erosion-measurements
        { measurement-id: measurement-id }
        {
          location-id: location-id,
          surveyor: tx-sender,
          measurement-date: block-height,
          beach-width: beach-width,
          sand-volume: sand-volume,
          erosion-rate: erosion-rate,
          weather-conditions: weather-conditions,
          wave-height: wave-height,
          tide-level: tide-level,
          measurement-method: measurement-method
        }
      )

      ;; Update location last measurement date
      (match location-info
        location-data (map-set monitoring-locations
          { location-id: location-id }
          (merge location-data { last-measurement-date: block-height })
        )
        false
      )

      ;; Check if erosion rate exceeds thresholds
      (let
        (
          (new-risk-level
            (if (>= erosion-rate (var-get critical-erosion-threshold))
              "CRITICAL"
              (if (>= erosion-rate (var-get moderate-erosion-threshold))
                "MODERATE"
                "LOW"
              )
            )
          )
        )
        (begin
          ;; Update risk level if changed
          (match location-info
            location-data (map-set monitoring-locations
              { location-id: location-id }
              (merge location-data { erosion-risk-level: new-risk-level })
            )
            false
          )

          (var-set next-measurement-id (+ measurement-id u1))
          (ok { measurement-id: measurement-id, risk-level: new-risk-level })
        )
      )
    )
  )
)

;; Replenishment Project Management
(define-public (create-replenishment-project
  (location-id uint)
  (project-name (string-ascii 50))
  (planned-completion uint)
  (sand-volume-planned uint)
  (project-cost uint)
  (contractor principal))
  (let
    (
      (project-id (var-get next-project-id))
    )
    (begin
      (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
      (asserts! (is-some (map-get? monitoring-locations { location-id: location-id })) ERR-LOCATION-NOT-FOUND)
      (asserts! (> planned-completion block-height) ERR-INVALID-MEASUREMENT)
      (asserts! (and (> sand-volume-planned u0) (> project-cost u0)) ERR-INVALID-MEASUREMENT)

      (map-set replenishment-projects
        { project-id: project-id }
        {
          location-id: location-id,
          project-name: project-name,
          start-date: block-height,
          planned-completion: planned-completion,
          actual-completion: none,
          sand-volume-planned: sand-volume-planned,
          sand-volume-actual: u0,
          project-cost: project-cost,
          contractor: contractor,
          status: "PLANNING",
          environmental-impact-assessed: false
        }
      )

      (var-set next-project-id (+ project-id u1))
      (ok project-id)
    )
  )
)

(define-public (update-project-status (project-id uint) (new-status (string-ascii 15)))
  (begin
    (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
    (match (map-get? replenishment-projects { project-id: project-id })
      project-data (ok (map-set replenishment-projects
        { project-id: project-id }
        (merge project-data { status: new-status })
      ))
      ERR-PROJECT-NOT-FOUND
    )
  )
)

(define-public (complete-project (project-id uint) (actual-sand-volume uint))
  (begin
    (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> actual-sand-volume u0) ERR-INVALID-MEASUREMENT)
    (match (map-get? replenishment-projects { project-id: project-id })
      project-data (ok (map-set replenishment-projects
        { project-id: project-id }
        (merge project-data {
          status: "COMPLETED",
          actual-completion: (some block-height),
          sand-volume-actual: actual-sand-volume
        })
      ))
      ERR-PROJECT-NOT-FOUND
    )
  )
)

;; Environmental Assessment Functions
(define-public (submit-environmental-assessment
  (project-id uint)
  (wildlife-impact-score uint)
  (water-quality-impact uint)
  (vegetation-impact uint)
  (overall-rating (string-ascii 15))
  (mitigation-measures (string-ascii 200)))
  (begin
    (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? replenishment-projects { project-id: project-id })) ERR-PROJECT-NOT-FOUND)
    (asserts! (and (<= wildlife-impact-score u10) (<= water-quality-impact u10) (<= vegetation-impact u10)) ERR-INVALID-MEASUREMENT)

    (map-set environmental-assessments
      { project-id: project-id }
      {
        assessment-date: block-height,
        assessor: tx-sender,
        wildlife-impact-score: wildlife-impact-score,
        water-quality-impact: water-quality-impact,
        vegetation-impact: vegetation-impact,
        overall-rating: overall-rating,
        mitigation-measures: mitigation-measures,
        approved: false
      }
    )

    ;; Update project to indicate assessment completed
    (match (map-get? replenishment-projects { project-id: project-id })
      project-data (ok (map-set replenishment-projects
        { project-id: project-id }
        (merge project-data { environmental-impact-assessed: true })
      ))
      ERR-PROJECT-NOT-FOUND
    )
  )
)

(define-public (approve-environmental-assessment (project-id uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (match (map-get? environmental-assessments { project-id: project-id })
      assessment-data (ok (map-set environmental-assessments
        { project-id: project-id }
        (merge assessment-data { approved: true })
      ))
      ERR-PROJECT-NOT-FOUND
    )
  )
)

;; Infrastructure Impact Assessment
(define-public (assess-infrastructure-impact
  (location-id uint)
  (structures-at-risk uint)
  (estimated-damage-cost uint)
  (protection-measures (string-ascii 100))
  (priority-level uint))
  (begin
    (asserts! (default-to false (map-get? authorized-surveyors tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? monitoring-locations { location-id: location-id })) ERR-LOCATION-NOT-FOUND)
    (asserts! (and (>= priority-level u1) (<= priority-level u5)) ERR-INVALID-MEASUREMENT)

    (ok (map-set infrastructure-impact
      { location-id: location-id }
      {
        structures-at-risk: structures-at-risk,
        estimated-damage-cost: estimated-damage-cost,
        protection-measures: protection-measures,
        priority-level: priority-level,
        last-assessment: block-height
      }
    ))
  )
)

;; Threshold Management
(define-public (update-critical-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (> new-threshold u0) (< new-threshold u200)) ERR-INVALID-MEASUREMENT)
    (ok (var-set critical-erosion-threshold new-threshold))
  )
)

(define-public (update-moderate-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (> new-threshold u0) (< new-threshold (var-get critical-erosion-threshold))) ERR-INVALID-MEASUREMENT)
    (ok (var-set moderate-erosion-threshold new-threshold))
  )
)

;; Read-only Functions
(define-read-only (get-monitoring-location (location-id uint))
  (map-get? monitoring-locations { location-id: location-id })
)

(define-read-only (get-erosion-measurement (measurement-id uint))
  (map-get? erosion-measurements { measurement-id: measurement-id })
)

(define-read-only (get-replenishment-project (project-id uint))
  (map-get? replenishment-projects { project-id: project-id })
)

(define-read-only (get-environmental-assessment (project-id uint))
  (map-get? environmental-assessments { project-id: project-id })
)

(define-read-only (get-infrastructure-impact (location-id uint))
  (map-get? infrastructure-impact { location-id: location-id })
)

(define-read-only (is-authorized-surveyor (surveyor principal))
  (default-to false (map-get? authorized-surveyors surveyor))
)

(define-read-only (get-erosion-thresholds)
  {
    critical: (var-get critical-erosion-threshold),
    moderate: (var-get moderate-erosion-threshold)
  }
)

(define-read-only (get-next-location-id)
  (var-get next-location-id)
)

(define-read-only (get-next-measurement-id)
  (var-get next-measurement-id)
)

(define-read-only (get-next-project-id)
  (var-get next-project-id)
)
