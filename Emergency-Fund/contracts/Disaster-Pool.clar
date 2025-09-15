;; Community-Driven Disaster Insurance Smart Contract
;; A decentralized insurance system where community members pool funds
;; to provide disaster relief and insurance coverage

;; Error Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-POLICY-NOT-FOUND (err u102))
(define-constant ERR-CLAIM-NOT-FOUND (err u103))
(define-constant ERR-POLICY-EXPIRED (err u104))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-POLICY-ALREADY-EXISTS (err u107))
(define-constant ERR-VOTING-PERIOD-ENDED (err u108))
(define-constant ERR-ALREADY-VOTED (err u109))
(define-constant ERR-MINIMUM-PREMIUM-NOT-MET (err u110))
(define-constant ERR-INVALID-DISASTER-TYPE (err u111))
(define-constant ERR-CLAIM-VOTING-NOT-STARTED (err u112))
(define-constant ERR-INSUFFICIENT-COMMUNITY-SUPPORT (err u113))
(define-constant ERR-INVALID-EVIDENCE-HASH (err u114))

;; Validation Constants
(define-constant MIN-PREMIUM u1000000) ;; 1 STX minimum premium
(define-constant MAX-COVERAGE u100000000000) ;; 100,000 STX max coverage
(define-constant VOTING-PERIOD u144) ;; ~24 hours in blocks
(define-constant MIN-VOTES-REQUIRED u3)
(define-constant APPROVAL-THRESHOLD u66) ;; 66% approval required

;; Contract owner
(define-constant contract-owner tx-sender)

;; Data Variables
(define-data-var total-pool-funds uint u0)
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var emergency-fund uint u0)

;; Policy status constants
(define-constant policy-active u1)
(define-constant policy-expired u2)
(define-constant policy-cancelled u3)

;; Claim status constants
(define-constant claim-pending u1)
(define-constant claim-approved u2)
(define-constant claim-rejected u3)
(define-constant claim-paid u4)

;; Disaster types
(define-constant disaster-flood u1)
(define-constant disaster-fire u2)
(define-constant disaster-earthquake u3)
(define-constant disaster-hurricane u4)
(define-constant disaster-other u5)

;; Data Maps
(define-map insurance-policies 
    uint 
    {
        holder: principal,
        premium-paid: uint,
        coverage-amount: uint,
        disaster-types: (list 5 uint),
        start-block: uint,
        end-block: uint,
        status: uint,
        claims-count: uint
    }
)

(define-map insurance-claims 
    uint 
    {
        policy-id: uint,
        claimant: principal,
        disaster-type: uint,
        damage-amount: uint,
        evidence-hash: (buff 32),
        claim-block: uint,
        voting-end-block: uint,
        status: uint,
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        payout-amount: uint
    }
)

(define-map community-members principal uint) ;; member -> stake amount
(define-map member-voting-power principal uint)
(define-map claim-votes {claim-id: uint, voter: principal} bool)
(define-map policy-holder-history principal (list 50 uint))

;; Read-only functions

(define-read-only (get-policy-details (policy-id uint))
    (map-get? insurance-policies policy-id)
)

(define-read-only (get-claim-details (claim-id uint))
    (map-get? insurance-claims claim-id)
)

(define-read-only (get-pool-balance)
    (var-get total-pool-funds)
)

(define-read-only (get-member-stake (member principal))
    (default-to u0 (map-get? community-members member))
)

(define-read-only (get-voting-power (member principal))
    (default-to u0 (map-get? member-voting-power member))
)

(define-read-only (has-voted (claim-id uint) (voter principal))
    (default-to false (map-get? claim-votes {claim-id: claim-id, voter: voter}))
)

(define-read-only (get-member-policies (member principal))
    (default-to (list) (map-get? policy-holder-history member))
)

(define-read-only (calculate-voting-power (stake-amount uint))
    (if (> stake-amount u0)
        (+ u1 (/ stake-amount u10000000)) ;; Base vote + 1 per 10 STX staked
        u0
    )
)

(define-read-only (is-disaster-type-valid (disaster-type uint))
    (and (>= disaster-type disaster-flood) (<= disaster-type disaster-other))
)

(define-read-only (is-policy-active (policy-id uint))
    (match (map-get? insurance-policies policy-id)
        policy-data (and 
            (is-eq (get status policy-data) policy-active)
            (< stacks-block-height (get end-block policy-data))
        )
        false
    )
)

;; Private functions

(define-private (update-member-voting-power (member principal) (new-stake uint))
    (let ((new-power (calculate-voting-power new-stake)))
        (map-set member-voting-power member new-power)
        new-power
    )
)

(define-private (add-policy-to-history (holder principal) (policy-id uint))
    (let ((current-history (default-to (list) (map-get? policy-holder-history holder))))
        (if (< (len current-history) u50)
            (map-set policy-holder-history holder (unwrap-panic (as-max-len? (append current-history policy-id) u50)))
            ;; If at max, remove first element and add new one
            (map-set policy-holder-history holder 
                (unwrap-panic (as-max-len? 
                    (append (default-to (list) (slice? current-history u1 u50)) policy-id) 
                    u50
                ))
            )
        )
        true
    )
)

(define-private (validate-disaster-types (disaster-types (list 5 uint)))
    (fold check-disaster-type disaster-types true)
)

(define-private (check-disaster-type (disaster-type uint) (acc bool))
    (and acc (is-disaster-type-valid disaster-type))
)

(define-private (validate-evidence-hash (evidence-hash (buff 32)))
    ;; Check that the evidence hash is not empty (all zeros)
    (not (is-eq evidence-hash 0x0000000000000000000000000000000000000000000000000000000000000000))
)

;; Public functions

;; Join the community by staking funds
(define-public (join-community (stake-amount uint))
    (begin
        (asserts! (> stake-amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
        (let (
            (current-stake (get-member-stake tx-sender))
            (new-total-stake (+ current-stake stake-amount))
        )
            (map-set community-members tx-sender new-total-stake)
            (update-member-voting-power tx-sender new-total-stake)
            (var-set total-pool-funds (+ (var-get total-pool-funds) stake-amount))
            (ok new-total-stake)
        )
    )
)

;; Purchase insurance policy
(define-public (purchase-policy 
    (premium uint) 
    (coverage-amount uint) 
    (disaster-types (list 5 uint))
    (duration-blocks uint)
)
    (begin
        ;; Validation
        (asserts! (>= premium MIN-PREMIUM) ERR-MINIMUM-PREMIUM-NOT-MET)
        (asserts! (<= coverage-amount MAX-COVERAGE) ERR-INVALID-AMOUNT)
        (asserts! (> (len disaster-types) u0) ERR-INVALID-DISASTER-TYPE)
        (asserts! (validate-disaster-types disaster-types) ERR-INVALID-DISASTER-TYPE)
        (asserts! (> duration-blocks u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer premium to contract
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        
        (let ((policy-id (var-get next-policy-id)))
            ;; Create policy
            (map-set insurance-policies policy-id {
                holder: tx-sender,
                premium-paid: premium,
                coverage-amount: coverage-amount,
                disaster-types: disaster-types,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                status: policy-active,
                claims-count: u0
            })
            
            ;; Update tracking variables
            (var-set next-policy-id (+ policy-id u1))
            (var-set total-pool-funds (+ (var-get total-pool-funds) premium))
            (add-policy-to-history tx-sender policy-id)
            
            (ok policy-id)
        )
    )
)

;; File an insurance claim
(define-public (file-claim 
    (policy-id uint) 
    (disaster-type uint) 
    (damage-amount uint)
    (evidence-hash (buff 32))
)
    (let (
        (policy-data (unwrap! (map-get? insurance-policies policy-id) ERR-POLICY-NOT-FOUND))
        (claim-id (var-get next-claim-id))
        ;; Validate evidence hash to address the security warning
        (validated-evidence-hash (begin 
            (asserts! (validate-evidence-hash evidence-hash) ERR-INVALID-EVIDENCE-HASH)
            evidence-hash
        ))
    )
        ;; Validation
        (asserts! (is-eq (get holder policy-data) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-policy-active policy-id) ERR-POLICY-EXPIRED)
        (asserts! (is-some (index-of (get disaster-types policy-data) disaster-type)) ERR-INVALID-DISASTER-TYPE)
        (asserts! (> damage-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= damage-amount (get coverage-amount policy-data)) ERR-INVALID-AMOUNT)
        
        ;; Create claim with validated evidence hash
        (map-set insurance-claims claim-id {
            policy-id: policy-id,
            claimant: tx-sender,
            disaster-type: disaster-type,
            damage-amount: damage-amount,
            evidence-hash: validated-evidence-hash,
            claim-block: stacks-block-height,
            voting-end-block: (+ stacks-block-height VOTING-PERIOD),
            status: claim-pending,
            votes-for: u0,
            votes-against: u0,
            total-votes: u0,
            payout-amount: u0
        })
        
        ;; Update policy claims count
        (map-set insurance-policies policy-id 
            (merge policy-data {claims-count: (+ (get claims-count policy-data) u1)})
        )
        
        (var-set next-claim-id (+ claim-id u1))
        (ok claim-id)
    )
)

;; Vote on a claim (community governance)
(define-public (vote-on-claim (claim-id uint) (approve bool))
    (let (
        (claim-data (unwrap! (map-get? insurance-claims claim-id) ERR-CLAIM-NOT-FOUND))
        (voter-power (get-voting-power tx-sender))
    )
        ;; Validation
        (asserts! (> voter-power u0) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status claim-data) claim-pending) ERR-CLAIM-ALREADY-PROCESSED)
        (asserts! (< stacks-block-height (get voting-end-block claim-data)) ERR-VOTING-PERIOD-ENDED)
        (asserts! (not (has-voted claim-id tx-sender)) ERR-ALREADY-VOTED)
        
        ;; Record vote
        (map-set claim-votes {claim-id: claim-id, voter: tx-sender} approve)
        
        ;; Update claim vote counts
        (let (
            (new-votes-for (if approve (+ (get votes-for claim-data) voter-power) (get votes-for claim-data)))
            (new-votes-against (if approve (get votes-against claim-data) (+ (get votes-against claim-data) voter-power)))
            (new-total-votes (+ (get total-votes claim-data) voter-power))
        )
            (map-set insurance-claims claim-id 
                (merge claim-data {
                    votes-for: new-votes-for,
                    votes-against: new-votes-against,
                    total-votes: new-total-votes
                })
            )
        )
        
        (ok true)
    )
)

;; Process claim after voting period
(define-public (process-claim (claim-id uint))
    (let (
        (claim-data (unwrap! (map-get? insurance-claims claim-id) ERR-CLAIM-NOT-FOUND))
        (policy-data (unwrap! (map-get? insurance-policies (get policy-id claim-data)) ERR-POLICY-NOT-FOUND))
    )
        ;; Validation
        (asserts! (is-eq (get status claim-data) claim-pending) ERR-CLAIM-ALREADY-PROCESSED)
        (asserts! (>= stacks-block-height (get voting-end-block claim-data)) ERR-CLAIM-VOTING-NOT-STARTED)
        (asserts! (>= (get total-votes claim-data) MIN-VOTES-REQUIRED) ERR-INSUFFICIENT-COMMUNITY-SUPPORT)
        
        ;; Calculate approval percentage
        (let (
            (approval-percentage (if (> (get total-votes claim-data) u0)
                (/ (* (get votes-for claim-data) u100) (get total-votes claim-data))
                u0
            ))
            (approved (>= approval-percentage APPROVAL-THRESHOLD))
        )
            (if approved
                ;; Approve and pay claim
                (let ((payout-amount (if (<= (get damage-amount claim-data) (get coverage-amount policy-data))
                                        (get damage-amount claim-data)
                                        (get coverage-amount policy-data))))
                    (asserts! (>= (var-get total-pool-funds) payout-amount) ERR-INSUFFICIENT-FUNDS)
                    
                    ;; Transfer payout
                    (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim-data))))
                    
                    ;; Update claim status
                    (map-set insurance-claims claim-id 
                        (merge claim-data {
                            status: claim-paid,
                            payout-amount: payout-amount
                        })
                    )
                    
                    ;; Update pool funds
                    (var-set total-pool-funds (- (var-get total-pool-funds) payout-amount))
                    (ok {approved: true, payout: payout-amount})
                )
                ;; Reject claim
                (begin
                    (map-set insurance-claims claim-id 
                        (merge claim-data {status: claim-rejected})
                    )
                    (ok {approved: false, payout: u0})
                )
            )
        )
    )
)

;; Withdraw stake (with conditions)
(define-public (withdraw-stake (amount uint))
    (let (
        (current-stake (get-member-stake tx-sender))
        (new-stake (- current-stake amount))
    )
        (asserts! (>= current-stake amount) ERR-INSUFFICIENT-FUNDS)
        (asserts! (>= (var-get total-pool-funds) amount) ERR-INSUFFICIENT-FUNDS)
        
        ;; Update member stake
        (if (is-eq new-stake u0)
            (map-delete community-members tx-sender)
            (map-set community-members tx-sender new-stake)
        )
        
        ;; Update voting power
        (update-member-voting-power tx-sender new-stake)
        
        ;; Transfer funds
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (var-set total-pool-funds (- (var-get total-pool-funds) amount))
        
        (ok new-stake)
    )
)

;; Emergency functions (contract owner only)
(define-public (emergency-pause-contract)
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        ;; Implementation would involve additional state variables for pausing
        (ok true)
    )
)

(define-public (add-emergency-funds)
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (let ((contributed-amount (stx-get-balance tx-sender)))
            (try! (stx-transfer? contributed-amount tx-sender (as-contract tx-sender)))
            (var-set emergency-fund (+ (var-get emergency-fund) contributed-amount))
            (var-set total-pool-funds (+ (var-get total-pool-funds) contributed-amount))
            (ok contributed-amount)
        )
    )
)