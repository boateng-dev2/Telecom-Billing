;; Wireless Telecommunications Billing Platform
;; A decentralized billing and subscription management platform for wireless service providers
;; Enables transparent pricing, automated billing cycles, usage tracking, payment processing,
;; and customer dispute resolution with on-chain verification and accountability

(define-constant contract-owner tx-sender)
(define-constant minimum-subscription-price u100)
(define-constant maximum-subscription-price u100000000)
(define-constant dispute-resolution-window u144)
(define-constant maximum-overage-rate-multiplier u5)
(define-constant billing-cycle-duration u4320)

;; Maximum usage limits to prevent overflow
(define-constant maximum-data-megabytes u1000000000)
(define-constant maximum-voice-minutes u10000000)
(define-constant maximum-text-messages u10000000)
(define-constant maximum-plan-identifier u1000000)

(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-PERMISSION-DENIED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-SUBSCRIPTION-INACTIVE (err u105))
(define-constant ERR-RESOURCE-ALREADY-EXISTS (err u106))
(define-constant ERR-INVALID-PARAMETERS (err u107))
(define-constant ERR-PAYMENT-PROCESSING-FAILED (err u108))
(define-constant ERR-DISPUTE-DEADLINE-EXCEEDED (err u109))
(define-constant ERR-SERVICE-UNAVAILABLE (err u110))
(define-constant ERR-USAGE-LIMIT-EXCEEDED (err u111))
(define-constant ERR-REFUND-PROCESSING-FAILED (err u112))
(define-constant ERR-VALIDATION-FAILED (err u113))

(define-map wireless-service-plans
    { service-provider: principal, plan-identifier: uint }
    {
        plan-name: (string-ascii 64),
        plan-description: (string-ascii 256),
        monthly-subscription-fee: uint,
        included-data-megabytes: uint,
        included-voice-minutes: uint,
        included-text-messages: uint,
        excess-data-rate-per-mb: uint,
        excess-voice-rate-per-minute: uint,
        excess-sms-rate-per-message: uint,
        plan-availability-status: bool,
        plan-creation-timestamp: uint
    }
)

(define-map customer-subscriptions
    { subscriber: principal, service-provider: principal }
    {
        active-plan-identifier: uint,
        subscription-start-timestamp: uint,
        subscription-end-timestamp: uint,
        recurring-payment-amount: uint,
        automatic-renewal-enabled: bool,
        current-subscription-status: (string-ascii 16),
        most-recent-payment-timestamp: uint,
        payment-grace-period-end: uint
    }
)

(define-map billing-cycle-usage
    { subscriber: principal, service-provider: principal, cycle-start-timestamp: uint }
    {
        data-consumed-megabytes: uint,
        voice-minutes-consumed: uint,
        text-messages-sent: uint,
        usage-last-updated-timestamp: uint
    }
)

(define-map customer-billing-statements
    { subscriber: principal, service-provider: principal, cycle-start-timestamp: uint }
    {
        subscription-base-charges: uint,
        overage-usage-charges: uint,
        total-invoice-amount: uint,
        invoice-payment-status: (string-ascii 16),
        payment-due-timestamp: uint,
        payment-received-timestamp: uint,
        invoice-generation-timestamp: uint
    }
)

(define-map transaction-payment-records
    uint
    {
        paying-customer: principal,
        receiving-provider: principal,
        transaction-amount: uint,
        transaction-category: (string-ascii 16),
        blockchain-transaction-hash: (buff 32),
        transaction-timestamp: uint,
        transaction-completion-status: (string-ascii 16)
    }
)

(define-map customer-billing-disputes
    uint
    {
        disputing-customer: principal,
        dispute-target-provider: principal,
        disputed-billing-cycle: uint,
        disputed-charge-amount: uint,
        dispute-explanation: (string-ascii 256),
        dispute-resolution-status: (string-ascii 16),
        dispute-filed-timestamp: uint,
        dispute-closed-timestamp: uint,
        resolution-outcome-details: (string-ascii 256)
    }
)

(define-map registered-service-providers
    principal
    {
        provider-business-name: (string-ascii 64),
        provider-business-description: (string-ascii 256),
        provider-operational-status: bool,
        provider-trust-rating: uint,
        active-subscriber-count: uint,
        provider-registration-timestamp: uint,
        provider-support-contact: (string-ascii 128)
    }
)

(define-data-var next-payment-transaction-id uint u1)
(define-data-var next-dispute-identifier uint u1)

;; Helper function to validate string is not empty
(define-private (is-valid-string (str (string-ascii 256)))
    (> (len str) u0)
)

;; Helper function to validate principal is not contract-caller
(define-private (is-valid-principal (principal-to-check principal))
    (not (is-eq principal-to-check (as-contract tx-sender)))
)

;; Register a new wireless service provider
(define-public (register-service-provider 
    (business-name (string-ascii 64))
    (business-description (string-ascii 256))
    (support-contact (string-ascii 128)))
    (let
        (
            (existing-provider (map-get? registered-service-providers tx-sender))
        )
        ;; Validate input strings
        (asserts! (> (len business-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len business-description) u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len support-contact) u0) ERR-INVALID-PARAMETERS)
        (asserts! (is-none existing-provider) ERR-RESOURCE-ALREADY-EXISTS)
        
        (ok (map-set registered-service-providers
            tx-sender
            {
                provider-business-name: business-name,
                provider-business-description: business-description,
                provider-operational-status: true,
                provider-trust-rating: u100,
                active-subscriber-count: u0,
                provider-registration-timestamp: stacks-block-height,
                provider-support-contact: support-contact
            }
        ))
    )
)

;; Create a new service plan
(define-public (create-wireless-service-plan
    (plan-identifier uint)
    (plan-name (string-ascii 64))
    (plan-description (string-ascii 256))
    (monthly-fee uint)
    (included-data uint)
    (included-voice uint)
    (included-sms uint)
    (excess-data-rate uint)
    (excess-voice-rate uint)
    (excess-sms-rate uint))
    (let
        (
            (provider-info (unwrap! (map-get? registered-service-providers tx-sender) ERR-UNAUTHORIZED-ACCESS))
            (existing-plan (map-get? wireless-service-plans { service-provider: tx-sender, plan-identifier: plan-identifier }))
        )
        ;; Validate all inputs
        (asserts! (is-none existing-plan) ERR-RESOURCE-ALREADY-EXISTS)
        (asserts! (> (len plan-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len plan-description) u0) ERR-INVALID-PARAMETERS)
        (asserts! (and (>= monthly-fee minimum-subscription-price) (<= monthly-fee maximum-subscription-price)) ERR-INVALID-AMOUNT)
        (asserts! (<= included-data maximum-data-megabytes) ERR-INVALID-PARAMETERS)
        (asserts! (<= included-voice maximum-voice-minutes) ERR-INVALID-PARAMETERS)
        (asserts! (<= included-sms maximum-text-messages) ERR-INVALID-PARAMETERS)
        (asserts! (<= plan-identifier maximum-plan-identifier) ERR-INVALID-PARAMETERS)
        
        ;; Validate overage rates
        (asserts! (<= excess-data-rate (* (/ monthly-fee included-data) maximum-overage-rate-multiplier)) ERR-INVALID-AMOUNT)
        (asserts! (<= excess-voice-rate (* (/ monthly-fee included-voice) maximum-overage-rate-multiplier)) ERR-INVALID-AMOUNT)
        (asserts! (<= excess-sms-rate (* (/ monthly-fee included-sms) maximum-overage-rate-multiplier)) ERR-INVALID-AMOUNT)
        
        (ok (map-set wireless-service-plans
            { service-provider: tx-sender, plan-identifier: plan-identifier }
            {
                plan-name: plan-name,
                plan-description: plan-description,
                monthly-subscription-fee: monthly-fee,
                included-data-megabytes: included-data,
                included-voice-minutes: included-voice,
                included-text-messages: included-sms,
                excess-data-rate-per-mb: excess-data-rate,
                excess-voice-rate-per-minute: excess-voice-rate,
                excess-sms-rate-per-message: excess-sms-rate,
                plan-availability-status: true,
                plan-creation-timestamp: stacks-block-height
            }
        ))
    )
)

;; Subscribe to a service plan
(define-public (subscribe-to-plan
    (service-provider principal)
    (plan-identifier uint))
    (let
        (
            ;; Validate service provider exists first
            (provider-info (unwrap! (map-get? registered-service-providers service-provider) ERR-RESOURCE-NOT-FOUND))
            ;; Validate plan exists and get it
            (plan-details (unwrap! (map-get? wireless-service-plans { service-provider: service-provider, plan-identifier: plan-identifier }) ERR-RESOURCE-NOT-FOUND))
            (existing-subscription (map-get? customer-subscriptions { subscriber: tx-sender, service-provider: service-provider }))
        )
        ;; Validate inputs
        (asserts! (is-valid-principal service-provider) ERR-INVALID-PARAMETERS)
        (asserts! (<= plan-identifier maximum-plan-identifier) ERR-INVALID-PARAMETERS)
        (asserts! (get plan-availability-status plan-details) ERR-SERVICE-UNAVAILABLE)
        (asserts! (is-none existing-subscription) ERR-RESOURCE-ALREADY-EXISTS)
        (asserts! (get provider-operational-status provider-info) ERR-SERVICE-UNAVAILABLE)
        
        ;; Create subscription using validated data
        (ok (map-set customer-subscriptions
            { subscriber: tx-sender, service-provider: service-provider }
            {
                active-plan-identifier: plan-identifier,
                subscription-start-timestamp: stacks-block-height,
                subscription-end-timestamp: (+ stacks-block-height billing-cycle-duration),
                recurring-payment-amount: (get monthly-subscription-fee plan-details),
                automatic-renewal-enabled: true,
                current-subscription-status: "active",
                most-recent-payment-timestamp: u0,
                payment-grace-period-end: u0
            }
        ))
    )
)

;; Record usage for a subscriber
(define-public (record-usage
    (subscriber principal)
    (data-used uint)
    (voice-used uint)
    (sms-used uint))
    (let
        (
            ;; First validate that the subscription exists - this validates the subscriber parameter
            (subscription (unwrap! (map-get? customer-subscriptions { subscriber: subscriber, service-provider: tx-sender }) ERR-RESOURCE-NOT-FOUND))
            (cycle-start (get subscription-start-timestamp subscription))
            (current-usage (default-to 
                { data-consumed-megabytes: u0, voice-minutes-consumed: u0, text-messages-sent: u0, usage-last-updated-timestamp: u0 }
                (map-get? billing-cycle-usage { subscriber: subscriber, service-provider: tx-sender, cycle-start-timestamp: cycle-start })))
        )
        ;; Validate subscriber parameter
        (asserts! (is-valid-principal subscriber) ERR-INVALID-PARAMETERS)
        ;; Validate subscription is active
        (asserts! (is-eq (get current-subscription-status subscription) "active") ERR-SUBSCRIPTION-INACTIVE)
        
        ;; Validate usage amounts
        (asserts! (<= data-used maximum-data-megabytes) ERR-USAGE-LIMIT-EXCEEDED)
        (asserts! (<= voice-used maximum-voice-minutes) ERR-USAGE-LIMIT-EXCEEDED)
        (asserts! (<= sms-used maximum-text-messages) ERR-USAGE-LIMIT-EXCEEDED)
        
        ;; Calculate new totals
        (let
            (
                (new-data-total (+ (get data-consumed-megabytes current-usage) data-used))
                (new-voice-total (+ (get voice-minutes-consumed current-usage) voice-used))
                (new-sms-total (+ (get text-messages-sent current-usage) sms-used))
            )
            ;; Validate totals don't overflow
            (asserts! (<= new-data-total maximum-data-megabytes) ERR-USAGE-LIMIT-EXCEEDED)
            (asserts! (<= new-voice-total maximum-voice-minutes) ERR-USAGE-LIMIT-EXCEEDED)
            (asserts! (<= new-sms-total maximum-text-messages) ERR-USAGE-LIMIT-EXCEEDED)
            
            ;; Update usage using validated subscriber within the let block
            (ok (map-set billing-cycle-usage
                { subscriber: subscriber, service-provider: tx-sender, cycle-start-timestamp: cycle-start }
                {
                    data-consumed-megabytes: new-data-total,
                    voice-minutes-consumed: new-voice-total,
                    text-messages-sent: new-sms-total,
                    usage-last-updated-timestamp: stacks-block-height
                }
            ))
        )
    )
)

;; Generate invoice for a subscriber
(define-public (generate-invoice (subscriber principal))
    (let
        (
            ;; First validate that subscription exists - this validates the subscriber parameter
            (subscription (unwrap! (map-get? customer-subscriptions { subscriber: subscriber, service-provider: tx-sender }) ERR-RESOURCE-NOT-FOUND))
            (plan-details (unwrap! (map-get? wireless-service-plans { service-provider: tx-sender, plan-identifier: (get active-plan-identifier subscription) }) ERR-RESOURCE-NOT-FOUND))
            (cycle-start (get subscription-start-timestamp subscription))
            (usage-data (default-to 
                { data-consumed-megabytes: u0, voice-minutes-consumed: u0, text-messages-sent: u0, usage-last-updated-timestamp: u0 }
                (map-get? billing-cycle-usage { subscriber: subscriber, service-provider: tx-sender, cycle-start-timestamp: cycle-start })))
        )
        ;; Validate subscriber parameter
        (asserts! (is-valid-principal subscriber) ERR-INVALID-PARAMETERS)
        
        (let
            (
                (data-overage (if (> (get data-consumed-megabytes usage-data) (get included-data-megabytes plan-details))
                    (- (get data-consumed-megabytes usage-data) (get included-data-megabytes plan-details))
                    u0))
                (voice-overage (if (> (get voice-minutes-consumed usage-data) (get included-voice-minutes plan-details))
                    (- (get voice-minutes-consumed usage-data) (get included-voice-minutes plan-details))
                    u0))
                (sms-overage (if (> (get text-messages-sent usage-data) (get included-text-messages plan-details))
                    (- (get text-messages-sent usage-data) (get included-text-messages plan-details))
                    u0))
                (overage-charges (+ 
                    (* data-overage (get excess-data-rate-per-mb plan-details))
                    (+ (* voice-overage (get excess-voice-rate-per-minute plan-details))
                       (* sms-overage (get excess-sms-rate-per-message plan-details)))))
                (total-amount (+ (get monthly-subscription-fee plan-details) overage-charges))
            )
            ;; All operations using subscriber are within the validated let block
            (ok (map-set customer-billing-statements
                { subscriber: subscriber, service-provider: tx-sender, cycle-start-timestamp: cycle-start }
                {
                    subscription-base-charges: (get monthly-subscription-fee plan-details),
                    overage-usage-charges: overage-charges,
                    total-invoice-amount: total-amount,
                    invoice-payment-status: "pending",
                    payment-due-timestamp: (+ stacks-block-height u144),
                    payment-received-timestamp: u0,
                    invoice-generation-timestamp: stacks-block-height
                }
            ))
        )
    )
)

;; Process payment
(define-public (process-payment
    (service-provider principal)
    (payment-amount uint))
    (let
        (
            ;; Validate service provider exists first
            (provider-info (unwrap! (map-get? registered-service-providers service-provider) ERR-RESOURCE-NOT-FOUND))
            (subscription (unwrap! (map-get? customer-subscriptions { subscriber: tx-sender, service-provider: service-provider }) ERR-RESOURCE-NOT-FOUND))
            (cycle-start (get subscription-start-timestamp subscription))
            (billing-statement (unwrap! (map-get? customer-billing-statements { subscriber: tx-sender, service-provider: service-provider, cycle-start-timestamp: cycle-start }) ERR-RESOURCE-NOT-FOUND))
            (transaction-id (var-get next-payment-transaction-id))
        )
        ;; Validate inputs
        (asserts! (is-valid-principal service-provider) ERR-INVALID-PARAMETERS)
        (asserts! (is-eq (get invoice-payment-status billing-statement) "pending") ERR-INVALID-PARAMETERS)
        (asserts! (>= payment-amount (get total-invoice-amount billing-statement)) ERR-INSUFFICIENT-FUNDS)
        
        (try! (stx-transfer? payment-amount tx-sender service-provider))
        
        (map-set customer-billing-statements
            { subscriber: tx-sender, service-provider: service-provider, cycle-start-timestamp: cycle-start }
            (merge billing-statement {
                invoice-payment-status: "paid",
                payment-received-timestamp: stacks-block-height
            })
        )
        
        (map-set transaction-payment-records
            transaction-id
            {
                paying-customer: tx-sender,
                receiving-provider: service-provider,
                transaction-amount: payment-amount,
                transaction-category: "payment",
                blockchain-transaction-hash: 0x00,
                transaction-timestamp: stacks-block-height,
                transaction-completion-status: "completed"
            }
        )
        
        (var-set next-payment-transaction-id (+ transaction-id u1))
        (ok transaction-id)
    )
)

;; File a billing dispute
(define-public (file-billing-dispute
    (service-provider principal)
    (disputed-cycle uint)
    (disputed-amount uint)
    (explanation (string-ascii 256)))
    (let
        (
            ;; Validate service provider exists first
            (provider-info (unwrap! (map-get? registered-service-providers service-provider) ERR-RESOURCE-NOT-FOUND))
            (subscription (unwrap! (map-get? customer-subscriptions { subscriber: tx-sender, service-provider: service-provider }) ERR-RESOURCE-NOT-FOUND))
            (billing-statement (unwrap! (map-get? customer-billing-statements { subscriber: tx-sender, service-provider: service-provider, cycle-start-timestamp: disputed-cycle }) ERR-RESOURCE-NOT-FOUND))
            (dispute-id (var-get next-dispute-identifier))
        )
        ;; Validate inputs
        (asserts! (is-valid-principal service-provider) ERR-INVALID-PARAMETERS)
        (asserts! (> (len explanation) u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= (- stacks-block-height disputed-cycle) dispute-resolution-window) ERR-DISPUTE-DEADLINE-EXCEEDED)
        (asserts! (<= disputed-amount (get total-invoice-amount billing-statement)) ERR-INVALID-AMOUNT)
        
        (map-set customer-billing-disputes
            dispute-id
            {
                disputing-customer: tx-sender,
                dispute-target-provider: service-provider,
                disputed-billing-cycle: disputed-cycle,
                disputed-charge-amount: disputed-amount,
                dispute-explanation: explanation,
                dispute-resolution-status: "open",
                dispute-filed-timestamp: stacks-block-height,
                dispute-closed-timestamp: u0,
                resolution-outcome-details: ""
            }
        )
        
        (var-set next-dispute-identifier (+ dispute-id u1))
        (ok dispute-id)
    )
)

;; Resolve a dispute
(define-public (resolve-dispute
    (dispute-id uint)
    (resolution-status (string-ascii 16))
    (resolution-details (string-ascii 256))
    (refund-amount uint))
    (let
        (
            (dispute (unwrap! (map-get? customer-billing-disputes dispute-id) ERR-RESOURCE-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get dispute-target-provider dispute)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get dispute-resolution-status dispute) "open") ERR-INVALID-PARAMETERS)
        
        (if (> refund-amount u0)
            (try! (stx-transfer? refund-amount tx-sender (get disputing-customer dispute)))
            true
        )
        
        (ok (map-set customer-billing-disputes
            dispute-id
            (merge dispute {
                dispute-resolution-status: resolution-status,
                dispute-closed-timestamp: stacks-block-height,
                resolution-outcome-details: resolution-details
            })
        ))
    )
)

;; Read-only functions

(define-read-only (get-service-plan (service-provider principal) (plan-identifier uint))
    (map-get? wireless-service-plans { service-provider: service-provider, plan-identifier: plan-identifier })
)

(define-read-only (get-subscription-details (subscriber principal) (service-provider principal))
    (map-get? customer-subscriptions { subscriber: subscriber, service-provider: service-provider })
)

(define-read-only (get-usage-data (subscriber principal) (service-provider principal) (cycle-start uint))
    (map-get? billing-cycle-usage { subscriber: subscriber, service-provider: service-provider, cycle-start-timestamp: cycle-start })
)

(define-read-only (get-billing-statement (subscriber principal) (service-provider principal) (cycle-start uint))
    (map-get? customer-billing-statements { subscriber: subscriber, service-provider: service-provider, cycle-start-timestamp: cycle-start })
)

(define-read-only (get-payment-record (transaction-id uint))
    (map-get? transaction-payment-records transaction-id)
)

(define-read-only (get-dispute-details (dispute-id uint))
    (map-get? customer-billing-disputes dispute-id)
)

(define-read-only (get-provider-info (provider principal))
    (map-get? registered-service-providers provider)
)