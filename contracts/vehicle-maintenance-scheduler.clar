;; Vehicle Maintenance Scheduler Contract
;; Schedule vehicle maintenance and service intervals, track mileage and usage patterns
;; Predict maintenance needs, manage service appointments, and ensure fleet reliability

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_NOT_FOUND (err u301))
(define-constant ERR_ALREADY_EXISTS (err u302))
(define-constant ERR_INVALID_DATA (err u303))
(define-constant ERR_MAINTENANCE_OVERDUE (err u304))
(define-constant ERR_INVALID_SERVICE_TYPE (err u305))
(define-constant ERR_APPOINTMENT_CONFLICT (err u306))

;; Data Variables
(define-data-var next-vehicle-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var next-service-id uint u1)
(define-data-var next-appointment-id uint u1)

;; Data Maps
;; Vehicle registration and tracking
(define-map vehicles
    { vehicle-id: uint }
    {
        vin: (string-ascii 17),
        make: (string-ascii 50),
        model: (string-ascii 50),
        year: uint,
        vehicle-type: (string-ascii 30),
        current-mileage: uint,
        last-service-mileage: uint,
        service-interval-miles: uint,
        service-interval-days: uint,
        last-service-date: uint,
        is-active: bool,
        owner: principal,
        registration-date: uint
    }
)

;; Maintenance schedules
(define-map maintenance-schedules
    { maintenance-id: uint }
    {
        vehicle-id: uint,
        maintenance-type: (string-ascii 50),
        scheduled-date: uint,
        scheduled-mileage: uint,
        priority: uint,
        estimated-cost: uint,
        estimated-duration: uint,
        status: (string-ascii 20),
        created-by: principal,
        notes: (string-ascii 200)
    }
)

;; Service records
(define-map service-records
    { service-id: uint }
    {
        vehicle-id: uint,
        maintenance-id: uint,
        service-type: (string-ascii 50),
        service-date: uint,
        service-mileage: uint,
        actual-cost: uint,
        duration-hours: uint,
        technician: (string-ascii 100),
        parts-replaced: (string-ascii 200),
        service-center: (string-ascii 100),
        warranty-months: uint,
        completed-by: principal
    }
)

;; Service appointments
(define-map service-appointments
    { appointment-id: uint }
    {
        vehicle-id: uint,
        maintenance-id: uint,
        appointment-date: uint,
        appointment-time: uint,
        service-center: (string-ascii 100),
        service-advisor: (string-ascii 100),
        estimated-duration: uint,
        status: (string-ascii 20),
        created-by: principal,
        special-instructions: (string-ascii 200)
    }
)

;; Predictive maintenance data
(define-map predictive-maintenance
    { vehicle-id: uint, prediction-date: uint }
    {
        predicted-service-type: (string-ascii 50),
        predicted-mileage: uint,
        confidence-score: uint,
        risk-level: uint,
        recommended-action: (string-ascii 100),
        cost-estimate: uint,
        created-by: principal
    }
)

;; Vehicle usage patterns
(define-map usage-patterns
    { vehicle-id: uint, period-start: uint }
    {
        period-end: uint,
        miles-driven: uint,
        average-daily-miles: uint,
        harsh-braking-events: uint,
        rapid-acceleration-events: uint,
        idle-time-hours: uint,
        fuel-efficiency: uint,
        recorded-by: principal
    }
)

;; Read-only functions

;; Get vehicle information
(define-read-only (get-vehicle (vehicle-id uint))
    (map-get? vehicles { vehicle-id: vehicle-id })
)

;; Get maintenance schedule
(define-read-only (get-maintenance-schedule (maintenance-id uint))
    (map-get? maintenance-schedules { maintenance-id: maintenance-id })
)

;; Get service record
(define-read-only (get-service-record (service-id uint))
    (map-get? service-records { service-id: service-id })
)

;; Get service appointment
(define-read-only (get-service-appointment (appointment-id uint))
    (map-get? service-appointments { appointment-id: appointment-id })
)

;; Get predictive maintenance data
(define-read-only (get-predictive-maintenance (vehicle-id uint) (prediction-date uint))
    (map-get? predictive-maintenance { vehicle-id: vehicle-id, prediction-date: prediction-date })
)

;; Get usage patterns
(define-read-only (get-usage-patterns (vehicle-id uint) (period-start uint))
    (map-get? usage-patterns { vehicle-id: vehicle-id, period-start: period-start })
)

;; Check if maintenance is due
(define-read-only (is-maintenance-due (vehicle-id uint))
    (match (map-get? vehicles { vehicle-id: vehicle-id })
        vehicle (let
                    (
                        (current-mileage (get current-mileage vehicle))
                        (last-service-mileage (get last-service-mileage vehicle))
                        (service-interval (get service-interval-miles vehicle))
                        (last-service-date (get last-service-date vehicle))
                        (service-interval-days (get service-interval-days vehicle))
                        (miles-since-service (- current-mileage last-service-mileage))
                        (days-since-service (- stacks-block-height last-service-date))
                    )
                    (or 
                        (>= miles-since-service service-interval)
                        (>= days-since-service service-interval-days)
                    )
                )
        false
    )
)

;; Calculate next service mileage
(define-read-only (calculate-next-service-mileage (vehicle-id uint))
    (match (map-get? vehicles { vehicle-id: vehicle-id })
        vehicle (+ (get last-service-mileage vehicle) (get service-interval-miles vehicle))
        u0
    )
)

;; Get vehicle maintenance priority
(define-read-only (get-maintenance-priority (vehicle-id uint))
    (match (map-get? vehicles { vehicle-id: vehicle-id })
        vehicle (let
                    (
                        (current-mileage (get current-mileage vehicle))
                        (last-service-mileage (get last-service-mileage vehicle))
                        (service-interval (get service-interval-miles vehicle))
                        (miles-since-service (- current-mileage last-service-mileage))
                        (overdue-miles (if (>= miles-since-service service-interval) 
                                         (- miles-since-service service-interval) 
                                         u0))
                    )
                    (if (> overdue-miles u0)
                        (if (> overdue-miles (/ service-interval u4)) u3 u2) ;; High/Medium priority if overdue
                        u1 ;; Low priority if not due yet
                    )
                )
        u0
    )
)

;; Public functions

;; Register a new vehicle
(define-public (register-vehicle 
    (vin (string-ascii 17))
    (make (string-ascii 50))
    (model (string-ascii 50))
    (year uint)
    (vehicle-type (string-ascii 30))
    (current-mileage uint)
    (service-interval-miles uint)
    (service-interval-days uint)
)
    (let
        (
            (vehicle-id (var-get next-vehicle-id))
        )
        (asserts! (is-eq (len vin) u17) ERR_INVALID_DATA)
        (asserts! (> (len make) u0) ERR_INVALID_DATA)
        (asserts! (> (len model) u0) ERR_INVALID_DATA)
        (asserts! (> year u1900) ERR_INVALID_DATA)
        (asserts! (> service-interval-miles u0) ERR_INVALID_DATA)
        
        (map-set vehicles
            { vehicle-id: vehicle-id }
            {
                vin: vin,
                make: make,
                model: model,
                year: year,
                vehicle-type: vehicle-type,
                current-mileage: current-mileage,
                last-service-mileage: current-mileage,
                service-interval-miles: service-interval-miles,
                service-interval-days: service-interval-days,
                last-service-date: stacks-block-height,
                is-active: true,
                owner: tx-sender,
                registration-date: stacks-block-height
            }
        )
        
        (var-set next-vehicle-id (+ vehicle-id u1))
        (ok vehicle-id)
    )
)

;; Schedule maintenance
(define-public (schedule-maintenance
    (vehicle-id uint)
    (maintenance-type (string-ascii 50))
    (scheduled-date uint)
    (scheduled-mileage uint)
    (priority uint)
    (estimated-cost uint)
    (estimated-duration uint)
    (notes (string-ascii 200))
)
    (let
        (
            (maintenance-id (var-get next-maintenance-id))
        )
        (asserts! (is-some (map-get? vehicles { vehicle-id: vehicle-id })) ERR_NOT_FOUND)
        (asserts! (> (len maintenance-type) u0) ERR_INVALID_DATA)
        (asserts! (> scheduled-date stacks-block-height) ERR_INVALID_DATA)
        (asserts! (<= priority u3) ERR_INVALID_DATA)
        
        (map-set maintenance-schedules
            { maintenance-id: maintenance-id }
            {
                vehicle-id: vehicle-id,
                maintenance-type: maintenance-type,
                scheduled-date: scheduled-date,
                scheduled-mileage: scheduled-mileage,
                priority: priority,
                estimated-cost: estimated-cost,
                estimated-duration: estimated-duration,
                status: "scheduled",
                created-by: tx-sender,
                notes: notes
            }
        )
        
        (var-set next-maintenance-id (+ maintenance-id u1))
        (ok maintenance-id)
    )
)

;; Record completed service
(define-public (record-service
    (vehicle-id uint)
    (maintenance-id uint)
    (service-type (string-ascii 50))
    (service-mileage uint)
    (actual-cost uint)
    (duration-hours uint)
    (technician (string-ascii 100))
    (parts-replaced (string-ascii 200))
    (service-center (string-ascii 100))
    (warranty-months uint)
)
    (let
        (
            (service-id (var-get next-service-id))
        )
        (asserts! (is-some (map-get? vehicles { vehicle-id: vehicle-id })) ERR_NOT_FOUND)
        (asserts! (> (len service-type) u0) ERR_INVALID_DATA)
        (asserts! (> (len technician) u0) ERR_INVALID_DATA)
        
        ;; Record the service
        (map-set service-records
            { service-id: service-id }
            {
                vehicle-id: vehicle-id,
                maintenance-id: maintenance-id,
                service-type: service-type,
                service-date: stacks-block-height,
                service-mileage: service-mileage,
                actual-cost: actual-cost,
                duration-hours: duration-hours,
                technician: technician,
                parts-replaced: parts-replaced,
                service-center: service-center,
                warranty-months: warranty-months,
                completed-by: tx-sender
            }
        )
        
        ;; Update vehicle maintenance information
        (match (map-get? vehicles { vehicle-id: vehicle-id })
            vehicle (map-set vehicles
                        { vehicle-id: vehicle-id }
                        (merge vehicle {
                            last-service-mileage: service-mileage,
                            last-service-date: stacks-block-height,
                            current-mileage: service-mileage
                        })
                    )
            false
        )
        
        ;; Update maintenance schedule status if provided
        (if (> maintenance-id u0)
            (match (map-get? maintenance-schedules { maintenance-id: maintenance-id })
                schedule (map-set maintenance-schedules
                            { maintenance-id: maintenance-id }
                            (merge schedule { status: "completed" })
                        )
                false
            )
            true
        )
        
        (var-set next-service-id (+ service-id u1))
        (ok service-id)
    )
)

;; Create service appointment
(define-public (create-service-appointment
    (vehicle-id uint)
    (maintenance-id uint)
    (appointment-date uint)
    (appointment-time uint)
    (service-center (string-ascii 100))
    (service-advisor (string-ascii 100))
    (estimated-duration uint)
    (special-instructions (string-ascii 200))
)
    (let
        (
            (appointment-id (var-get next-appointment-id))
        )
        (asserts! (is-some (map-get? vehicles { vehicle-id: vehicle-id })) ERR_NOT_FOUND)
        (asserts! (> appointment-date stacks-block-height) ERR_INVALID_DATA)
        (asserts! (> (len service-center) u0) ERR_INVALID_DATA)
        
        (map-set service-appointments
            { appointment-id: appointment-id }
            {
                vehicle-id: vehicle-id,
                maintenance-id: maintenance-id,
                appointment-date: appointment-date,
                appointment-time: appointment-time,
                service-center: service-center,
                service-advisor: service-advisor,
                estimated-duration: estimated-duration,
                status: "scheduled",
                created-by: tx-sender,
                special-instructions: special-instructions
            }
        )
        
        (var-set next-appointment-id (+ appointment-id u1))
        (ok appointment-id)
    )
)

;; Update vehicle mileage
(define-public (update-mileage (vehicle-id uint) (new-mileage uint))
    (begin
        (match (map-get? vehicles { vehicle-id: vehicle-id })
            vehicle (begin
                        (asserts! (>= new-mileage (get current-mileage vehicle)) ERR_INVALID_DATA)
                        (map-set vehicles
                            { vehicle-id: vehicle-id }
                            (merge vehicle { current-mileage: new-mileage })
                        )
                        (ok true)
                     )
            ERR_NOT_FOUND
        )
    )
)

;; Create predictive maintenance analysis
(define-public (create-predictive-maintenance
    (vehicle-id uint)
    (predicted-service-type (string-ascii 50))
    (predicted-mileage uint)
    (confidence-score uint)
    (risk-level uint)
    (recommended-action (string-ascii 100))
    (cost-estimate uint)
)
    (begin
        (asserts! (is-some (map-get? vehicles { vehicle-id: vehicle-id })) ERR_NOT_FOUND)
        (asserts! (<= confidence-score u100) ERR_INVALID_DATA)
        (asserts! (<= risk-level u3) ERR_INVALID_DATA)
        
        (map-set predictive-maintenance
            { vehicle-id: vehicle-id, prediction-date: stacks-block-height }
            {
                predicted-service-type: predicted-service-type,
                predicted-mileage: predicted-mileage,
                confidence-score: confidence-score,
                risk-level: risk-level,
                recommended-action: recommended-action,
                cost-estimate: cost-estimate,
                created-by: tx-sender
            }
        )
        
        (ok true)
    )
)

;; Record usage patterns
(define-public (record-usage-patterns
    (vehicle-id uint)
    (period-end uint)
    (miles-driven uint)
    (harsh-braking-events uint)
    (rapid-acceleration-events uint)
    (idle-time-hours uint)
    (fuel-efficiency uint)
)
    (let
        (
            (period-start (- stacks-block-height u144)) ;; Approximately 1 day ago
            (average-daily-miles (/ miles-driven u1))
        )
        (asserts! (is-some (map-get? vehicles { vehicle-id: vehicle-id })) ERR_NOT_FOUND)
        (asserts! (> miles-driven u0) ERR_INVALID_DATA)
        
        (map-set usage-patterns
            { vehicle-id: vehicle-id, period-start: period-start }
            {
                period-end: period-end,
                miles-driven: miles-driven,
                average-daily-miles: average-daily-miles,
                harsh-braking-events: harsh-braking-events,
                rapid-acceleration-events: rapid-acceleration-events,
                idle-time-hours: idle-time-hours,
                fuel-efficiency: fuel-efficiency,
                recorded-by: tx-sender
            }
        )
        
        (ok true)
    )
)

;; title: vehicle-maintenance-scheduler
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

