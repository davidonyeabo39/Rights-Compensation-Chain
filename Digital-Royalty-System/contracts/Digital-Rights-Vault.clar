;; Digital Rights Management Platform Smart Contract
;; A comprehensive blockchain-based platform enabling content creators to register digital assets,
;; issue customizable licenses, automate royalty distributions, manage collaborative revenue sharing,
;; and resolve disputes through decentralized governance mechanisms.

;; Access control error codes
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))

;; Validation error codes
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-INVALID-LICENSE-TYPE (err u106))
(define-constant ERR-CONTENT-NOT-ACTIVE (err u107))
(define-constant ERR-LICENSE-EXPIRED (err u108))
(define-constant ERR-INVALID-DISPUTE-STATUS (err u109))
(define-constant ERR-INVALID-PERCENTAGE (err u110))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-TRANSFER-FAILED (err u112))
(define-constant ERR-INVALID-INPUT (err u113))

;; Platform administrator principal
(define-constant platform-owner tx-sender)

;; Sequential identifier generators
(define-data-var next-content-identifier uint u1)
(define-data-var next-license-identifier uint u1)
(define-data-var next-dispute-identifier uint u1)

;; Platform operational parameters
(define-data-var platform-fee-basis-points uint u250)
(define-data-var minimum-license-blocks uint u86400)
(define-data-var maximum-license-blocks uint u52560)

;; Digital asset metadata storage
(define-map digital-content-records
  { content-identifier: uint }
  {
    owner-principal: principal,
    content-title: (string-ascii 256),
    content-description: (string-utf8 1024),
    cryptographic-hash: (string-ascii 64),
    license-base-price: uint,
    creator-royalty-percentage: uint,
    availability-status: bool,
    registration-block-height: uint,
    issued-licenses-count: uint,
    accumulated-revenue: uint
  }
)

;; License agreement records
(define-map license-agreement-records
  { license-identifier: uint }
  {
    associated-content-id: uint,
    license-holder: principal,
    agreement-type: (string-ascii 32),
    activation-block-height: uint,
    expiration-block-height: uint,
    payment-amount: uint,
    agreement-active-status: bool
  }
)

;; User account information
(define-map user-account-profiles
  { account-principal: principal }
  {
    user-display-name: (string-utf8 64),
    hashed-email-address: (string-ascii 64),
    verification-status: bool,
    registered-content-count: uint,
    lifetime-earnings-total: uint,
    account-reputation-score: uint
  }
)

;; Dispute case records
(define-map dispute-case-records
  { dispute-identifier: uint }
  {
    disputed-content-id: uint,
    filing-party: principal,
    accused-party: principal,
    dispute-category: (string-ascii 32),
    case-description: (string-utf8 512),
    resolution-status: (string-ascii 16),
    filing-block-height: uint,
    resolution-block-height: (optional uint),
    resolving-moderator: (optional principal)
  }
)

;; Revenue distribution configurations
(define-map collaborative-revenue-splits
  { content-identifier: uint, recipient-principal: principal }
  { allocation-percentage: uint }
)

;; Platform moderator permissions
(define-map authorized-moderators
  { moderator-principal: principal }
  { authorization-status: bool, appointment-block-height: uint }
)

;; Fast license validity lookup
(define-map user-content-license-index
  { user-principal: principal, content-identifier: uint }
  { active-license-id: uint, license-expiry-height: uint }
)

;; Validates principal is not burn address
(define-private (validate-non-burn-address (address-to-check principal))
  (not (is-eq address-to-check 'ST000000000000000000002AMW42H)))

;; Ensures transfer recipient is valid and distinct from sender
(define-private (validate-transfer-recipient (recipient-address principal))
  (and (validate-non-burn-address recipient-address)
       (not (is-eq recipient-address tx-sender))))

;; Confirms moderator eligibility criteria
(define-private (validate-moderator-eligibility (potential-moderator principal))
  (and (validate-non-burn-address potential-moderator)
       (not (is-eq potential-moderator platform-owner))))

;; Validates email hash format requirements
(define-private (validate-email-hash-format (email-hash (string-ascii 64)))
  (and (> (len email-hash) u0) (<= (len email-hash) u64)))

;; Validates text description constraints
(define-private (validate-description-length (description-text (string-utf8 1024)))
  (and (> (len description-text) u0) (<= (len description-text) u1024)))

;; Confirms content ID is registered
(define-private (verify-content-registration (content-id uint))
  (and (> content-id u0) (< content-id (var-get next-content-identifier))))

;; Confirms license ID exists
(define-private (verify-license-existence (license-id uint))
  (and (> license-id u0) (< license-id (var-get next-license-identifier))))

;; Confirms dispute ID exists
(define-private (verify-dispute-existence (dispute-id uint))
  (and (> dispute-id u0) (< dispute-id (var-get next-dispute-identifier))))

;; Validates license category
(define-private (validate-license-category (license-category (string-ascii 32)))
  (or (is-eq license-category "commercial") 
      (is-eq license-category "personal") 
      (is-eq license-category "educational")))

;; Validates dispute classification
(define-private (validate-dispute-classification (category-type (string-ascii 32)))
  (or (is-eq category-type "copyright") 
      (is-eq category-type "plagiarism") 
      (is-eq category-type "misuse")))

;; Validates resolution status
(define-private (validate-resolution-status (status-value (string-ascii 16)))
  (or (is-eq status-value "resolved") 
      (is-eq status-value "dismissed")))

;; Checks active moderator status
(define-private (check-moderator-authorization (moderator-address principal))
  (match (map-get? authorized-moderators { moderator-principal: moderator-address })
    moderator-record (get authorization-status moderator-record)
    false))

;; Distributes payment between platform and content creator
(define-private (execute-payment-distribution (content-id uint) (total-payment uint))
  (match (retrieve-content-details content-id)
    content-information
    (let ((content-creator (get owner-principal content-information))
          (platform-commission (/ (* total-payment (var-get platform-fee-basis-points)) u10000))
          (creator-payment (- total-payment platform-commission)))
      (asserts! (>= total-payment platform-commission) ERR-INVALID-AMOUNT)
      (try! (stx-transfer? platform-commission tx-sender platform-owner))
      (try! (stx-transfer? creator-payment tx-sender content-creator))
      (ok true))
    ERR-NOT-FOUND))

;; Records earnings to user account
(define-private (record-user-earnings (user-address principal) (earnings-amount uint))
  (match (retrieve-user-account user-address)
    account-data
    (map-set user-account-profiles
      { account-principal: user-address }
      (merge account-data { lifetime-earnings-total: (+ (get lifetime-earnings-total account-data) earnings-amount) }))
    (map-set user-account-profiles
      { account-principal: user-address }
      {
        user-display-name: u"Default User",
        hashed-email-address: "default-hash",
        verification-status: false,
        registered-content-count: u0,
        lifetime-earnings-total: earnings-amount,
        account-reputation-score: u100
      })))

;; Retrieves digital content metadata
(define-read-only (retrieve-content-details (content-id uint))
  (map-get? digital-content-records { content-identifier: content-id }))

;; Retrieves license agreement data
(define-read-only (retrieve-license-details (license-id uint))
  (map-get? license-agreement-records { license-identifier: license-id }))

;; Retrieves user account information
(define-read-only (retrieve-user-account (user-address principal))
  (map-get? user-account-profiles { account-principal: user-address }))

;; Retrieves dispute case information
(define-read-only (retrieve-dispute-details (dispute-id uint))
  (map-get? dispute-case-records { dispute-identifier: dispute-id }))

;; Retrieves revenue sharing allocation
(define-read-only (retrieve-revenue-allocation (content-id uint) (recipient principal))
  (map-get? collaborative-revenue-splits { content-identifier: content-id, recipient-principal: recipient }))

;; Verifies user has valid active license
(define-read-only (verify-active-license (content-id uint) (user-address principal))
  (let ((current-block-height block-height))
    (match (map-get? user-content-license-index { user-principal: user-address, content-identifier: content-id })
      license-lookup
      (let ((license-id (get active-license-id license-lookup)))
        (match (retrieve-license-details license-id)
          license-information
          (and 
            (get agreement-active-status license-information)
            (<= (get activation-block-height license-information) current-block-height)
            (>= (get expiration-block-height license-information) current-block-height))
          false))
      false)))

;; Returns current platform fee rate
(define-read-only (retrieve-platform-fee-rate)
  (var-get platform-fee-basis-points))

;; Calculates license cost based on type
(define-read-only (compute-license-cost (content-id uint) (license-category (string-ascii 32)))
  (match (retrieve-content-details content-id)
    content-information
    (let ((base-pricing (get license-base-price content-information)))
      (if (is-eq license-category "commercial")
        (ok (* base-pricing u2))
        (if (is-eq license-category "educational") 
          (ok (/ base-pricing u2))
          (if (is-eq license-category "personal")
            (ok base-pricing)
            ERR-INVALID-LICENSE-TYPE))))
    ERR-NOT-FOUND))

;; Returns platform administrator address
(define-read-only (retrieve-administrator-address)
  platform-owner)

;; Creates new user account profile
(define-public (register-user-profile (display-name (string-utf8 64)) (email-hash (string-ascii 64)))
  (let ((registering-user tx-sender))
    (asserts! (is-none (retrieve-user-account registering-user)) ERR-ALREADY-EXISTS)
    (asserts! (> (len display-name) u0) ERR-INVALID-INPUT)
    (asserts! (validate-email-hash-format email-hash) ERR-INVALID-INPUT)
    (map-set user-account-profiles
      { account-principal: registering-user }
      {
        user-display-name: display-name,
        hashed-email-address: email-hash,
        verification-status: false,
        registered-content-count: u0,
        lifetime-earnings-total: u0,
        account-reputation-score: u100
      })
    (ok true)))

;; Modifies existing user profile
(define-public (modify-user-profile (display-name (string-utf8 64)) (email-hash (string-ascii 64)))
  (let ((updating-user tx-sender))
    (match (retrieve-user-account updating-user)
      existing-profile 
      (begin
        (asserts! (> (len display-name) u0) ERR-INVALID-INPUT)
        (asserts! (validate-email-hash-format email-hash) ERR-INVALID-INPUT)
        (map-set user-account-profiles
          { account-principal: updating-user }
          (merge existing-profile { user-display-name: display-name, hashed-email-address: email-hash }))
        (ok true))
      ERR-NOT-FOUND)))

;; Registers new digital content
(define-public (register-digital-content 
    (content-title (string-ascii 256)) 
    (content-description (string-utf8 1024)) 
    (cryptographic-hash (string-ascii 64))
    (base-price uint)
    (royalty-percentage uint))
  (let ((new-content-id (var-get next-content-identifier))
        (content-owner tx-sender)
        (current-block-height block-height))
    (asserts! (<= royalty-percentage u10000) ERR-INVALID-PERCENTAGE)
    (asserts! (> base-price u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len content-title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len cryptographic-hash) u0) ERR-INVALID-INPUT)
    (asserts! (validate-description-length content-description) ERR-INVALID-INPUT)
    (map-set digital-content-records
      { content-identifier: new-content-id }
      {
        owner-principal: content-owner,
        content-title: content-title,
        content-description: content-description,
        cryptographic-hash: cryptographic-hash,
        license-base-price: base-price,
        creator-royalty-percentage: royalty-percentage,
        availability-status: true,
        registration-block-height: current-block-height,
        issued-licenses-count: u0,
        accumulated-revenue: u0
      })
    (match (retrieve-user-account content-owner)
      existing-profile 
      (map-set user-account-profiles
        { account-principal: content-owner }
        (merge existing-profile { registered-content-count: (+ (get registered-content-count existing-profile) u1) }))
      (map-set user-account-profiles
        { account-principal: content-owner }
        {
          user-display-name: u"Default User",
          hashed-email-address: "default-hash",
          verification-status: false,
          registered-content-count: u1,
          lifetime-earnings-total: u0,
          account-reputation-score: u100
        }))
    (var-set next-content-identifier (+ new-content-id u1))
    (ok new-content-id)))

;; Updates content availability status
(define-public (update-content-availability (content-id uint) (active-status bool))
  (begin
    (asserts! (verify-content-registration content-id) ERR-INVALID-INPUT)
    (match (retrieve-content-details content-id)
      content-information
      (begin
        (asserts! (is-eq (get owner-principal content-information) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (map-set digital-content-records
          { content-identifier: content-id }
          (merge content-information { availability-status: active-status }))
        (ok true))
      ERR-NOT-FOUND)))

;; Modifies content base price
(define-public (modify-content-price (content-id uint) (updated-price uint))
  (begin
    (asserts! (verify-content-registration content-id) ERR-INVALID-INPUT)
    (asserts! (> updated-price u0) ERR-INVALID-AMOUNT)
    (match (retrieve-content-details content-id)
      content-information
      (begin
        (asserts! (is-eq (get owner-principal content-information) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (map-set digital-content-records
          { content-identifier: content-id }
          (merge content-information { license-base-price: updated-price }))
        (ok true))
      ERR-NOT-FOUND)))

;; Acquires license for content
(define-public (acquire-content-license 
    (content-id uint) 
    (license-category (string-ascii 32))
    (license-duration uint))
  (let ((content-information (unwrap! (retrieve-content-details content-id) ERR-NOT-FOUND))
        (new-license-id (var-get next-license-identifier))
        (current-block-height block-height)
        (calculated-fee (unwrap! (compute-license-cost content-id license-category) ERR-INVALID-LICENSE-TYPE)))
    (asserts! (verify-content-registration content-id) ERR-INVALID-INPUT)
    (asserts! (get availability-status content-information) ERR-CONTENT-NOT-ACTIVE)
    (asserts! (>= license-duration (var-get minimum-license-blocks)) ERR-INVALID-DURATION)
    (asserts! (<= license-duration (var-get maximum-license-blocks)) ERR-INVALID-DURATION)
    (asserts! (validate-license-category license-category) ERR-INVALID-LICENSE-TYPE)
    (asserts! (not (is-eq (get owner-principal content-information) tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (map-set license-agreement-records
      { license-identifier: new-license-id }
      {
        associated-content-id: content-id,
        license-holder: tx-sender,
        agreement-type: license-category,
        activation-block-height: current-block-height,
        expiration-block-height: (+ current-block-height license-duration),
        payment-amount: calculated-fee,
        agreement-active-status: true
      })
    (map-set user-content-license-index
      { user-principal: tx-sender, content-identifier: content-id }
      { active-license-id: new-license-id, license-expiry-height: (+ current-block-height license-duration) })
    (map-set digital-content-records
      { content-identifier: content-id }
      (merge content-information {
        issued-licenses-count: (+ (get issued-licenses-count content-information) u1),
        accumulated-revenue: (+ (get accumulated-revenue content-information) calculated-fee)
      }))
    (try! (execute-payment-distribution content-id calculated-fee))
    (record-user-earnings (get owner-principal content-information) calculated-fee)
    (var-set next-license-identifier (+ new-license-id u1))
    (ok new-license-id)))

;; Terminates active license agreement
(define-public (terminate-license (license-id uint))
  (begin
    (asserts! (verify-license-existence license-id) ERR-INVALID-INPUT)
    (match (retrieve-license-details license-id)
      license-information
      (let ((content-information (unwrap! (retrieve-content-details (get associated-content-id license-information)) ERR-NOT-FOUND)))
        (asserts! (or (is-eq (get owner-principal content-information) tx-sender) 
                      (is-eq (get license-holder license-information) tx-sender)) ERR-UNAUTHORIZED-ACCESS)
        (map-set license-agreement-records
          { license-identifier: license-id }
          (merge license-information { agreement-active-status: false }))
        (ok true))
      ERR-NOT-FOUND)))

;; Submits dispute case
(define-public (submit-dispute-case 
    (content-id uint) 
    (accused-party principal)
    (dispute-category (string-ascii 32))
    (case-description (string-utf8 512)))
  (let ((new-dispute-id (var-get next-dispute-identifier))
        (current-block-height block-height))
    (asserts! (verify-content-registration content-id) ERR-INVALID-INPUT)
    (asserts! (is-some (retrieve-content-details content-id)) ERR-NOT-FOUND)
    (asserts! (validate-dispute-classification dispute-category) ERR-INVALID-DISPUTE-STATUS)
    (asserts! (validate-description-length case-description) ERR-INVALID-INPUT)
    (asserts! (not (is-eq tx-sender accused-party)) ERR-INVALID-INPUT)
    (map-set dispute-case-records
      { dispute-identifier: new-dispute-id }
      {
        disputed-content-id: content-id,
        filing-party: tx-sender,
        accused-party: accused-party,
        dispute-category: dispute-category,
        case-description: case-description,
        resolution-status: "open",
        filing-block-height: current-block-height,
        resolution-block-height: none,
        resolving-moderator: none
      })
    (var-set next-dispute-identifier (+ new-dispute-id u1))
    (ok new-dispute-id)))

;; Resolves pending dispute
(define-public (resolve-dispute-case (dispute-id uint) (resolution-decision (string-ascii 16)))
  (begin
    (asserts! (verify-dispute-existence dispute-id) ERR-INVALID-INPUT)
    (match (retrieve-dispute-details dispute-id)
      dispute-information
      (let ((current-block-height block-height))
        (asserts! (or (is-eq tx-sender platform-owner) (check-moderator-authorization tx-sender)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get resolution-status dispute-information) "open") ERR-INVALID-DISPUTE-STATUS)
        (asserts! (validate-resolution-status resolution-decision) ERR-INVALID-DISPUTE-STATUS)
        (map-set dispute-case-records
          { dispute-identifier: dispute-id }
          (merge dispute-information {
            resolution-status: resolution-decision,
            resolution-block-height: (some current-block-height),
            resolving-moderator: (some tx-sender)
          }))
        (ok true))
      ERR-NOT-FOUND)))

;; Configures revenue sharing allocation
(define-public (configure-revenue-sharing (content-id uint) (recipient principal) (allocation-percentage uint))
  (begin
    (asserts! (verify-content-registration content-id) ERR-INVALID-INPUT)
    (asserts! (validate-transfer-recipient recipient) ERR-INVALID-INPUT)
    (match (retrieve-content-details content-id)
      content-information
      (begin
        (asserts! (is-eq (get owner-principal content-information) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= allocation-percentage u10000) ERR-INVALID-PERCENTAGE)
        (asserts! (> allocation-percentage u0) ERR-INVALID-PERCENTAGE)
        (map-set collaborative-revenue-splits
          { content-identifier: content-id, recipient-principal: recipient }
          { allocation-percentage: allocation-percentage })
        (ok true))
      ERR-NOT-FOUND)))

;; Removes revenue sharing configuration
(define-public (remove-revenue-allocation (content-id uint) (recipient principal))
  (begin
    (asserts! (verify-content-registration content-id) ERR-INVALID-INPUT)
    (asserts! (validate-non-burn-address recipient) ERR-INVALID-INPUT)
    (match (retrieve-content-details content-id)
      content-information
      (begin
        (asserts! (is-eq (get owner-principal content-information) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (map-delete collaborative-revenue-splits { content-identifier: content-id, recipient-principal: recipient })
        (ok true))
      ERR-NOT-FOUND)))

;; Grants moderator authorization
(define-public (grant-moderator-privileges (moderator-candidate principal))
  (begin
    (asserts! (is-eq tx-sender platform-owner) ERR-OWNER-ONLY)
    (asserts! (not (is-eq moderator-candidate platform-owner)) ERR-INVALID-INPUT)
    (map-set authorized-moderators
      { moderator-principal: moderator-candidate }
      { authorization-status: true, appointment-block-height: block-height })
    (ok true)))

;; Revokes moderator authorization
(define-public (revoke-moderator-privileges (moderator-address principal))
  (begin
    (asserts! (is-eq tx-sender platform-owner) ERR-OWNER-ONLY)
    (asserts! (validate-non-burn-address moderator-address) ERR-INVALID-INPUT)
    (match (map-get? authorized-moderators { moderator-principal: moderator-address })
      moderator-record
      (begin
        (map-set authorized-moderators
          { moderator-principal: moderator-address }
          (merge moderator-record { authorization-status: false }))
        (ok true))
      ERR-NOT-FOUND)))

;; Adjusts platform commission rate
(define-public (adjust-platform-commission (new-fee-rate uint))
  (begin
    (asserts! (is-eq tx-sender platform-owner) ERR-OWNER-ONLY)
    (asserts! (<= new-fee-rate u1000) ERR-INVALID-PERCENTAGE)
    (var-set platform-fee-basis-points new-fee-rate)
    (ok true)))

;; Verifies user account status
(define-public (verify-user-account (user-address principal))
  (begin
    (asserts! (or (is-eq tx-sender platform-owner) (check-moderator-authorization tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-non-burn-address user-address) ERR-INVALID-INPUT)
    (match (retrieve-user-account user-address)
      account-profile
      (begin
        (map-set user-account-profiles
          { account-principal: user-address }
          (merge account-profile { verification-status: true }))
        (ok true))
      ERR-NOT-FOUND)))

;; Configures license duration constraints
(define-public (configure-duration-constraints (minimum-blocks uint) (maximum-blocks uint))
  (begin
    (asserts! (is-eq tx-sender platform-owner) ERR-OWNER-ONLY)
    (asserts! (< minimum-blocks maximum-blocks) ERR-INVALID-DURATION)
    (asserts! (> minimum-blocks u0) ERR-INVALID-DURATION)
    (var-set minimum-license-blocks minimum-blocks)
    (var-set maximum-license-blocks maximum-blocks)
    (ok true)))