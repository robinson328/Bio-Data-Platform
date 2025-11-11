;; Biological Data Analytics Platform
;; Secure platform for storing, sharing, and analyzing biological research data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-DATASET-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMETERS (err u103))
(define-constant ERR-ACCESS-DENIED (err u104))
(define-constant ERR-INVALID-STATUS (err u105))
(define-constant ERR-ANALYSIS-NOT-FOUND (err u106))
(define-constant ERR-ALREADY-SHARED (err u107))
(define-constant ERR-NOT-SHARED (err u108))
(define-constant ERR-INVALID-AMOUNT (err u109))
(define-constant ERR-TRANSFER-FAILED (err u110))
(define-constant ERR-INVALID-RECIPIENT (err u111))

;; Data Variables
(define-data-var dataset-nonce uint u0)
(define-data-var analysis-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5%
(define-data-var min-data-price uint u1000000) ;; 1 STX minimum

;; Data Maps
(define-map datasets
    uint
    {
        owner: principal,
        data-hash: (string-ascii 64),
        metadata-uri: (string-utf8 256),
        data-type: (string-ascii 50),
        sample-count: uint,
        created-at: uint,
        is-public: bool,
        access-price: uint,
        total-accesses: uint,
        is-verified: bool
    }
)

(define-map dataset-access
    {dataset-id: uint, researcher: principal}
    {
        granted-at: uint,
        expires-at: uint,
        access-count: uint,
        payment-made: uint
    }
)

(define-map analysis-requests
    uint
    {
        requester: principal,
        dataset-id: uint,
        analysis-type: (string-ascii 50),
        parameters: (string-utf8 500),
        status: (string-ascii 20),
        result-hash: (optional (string-ascii 64)),
        requested-at: uint,
        completed-at: (optional uint),
        analyst: (optional principal)
    }
)

(define-map researcher-reputation
    principal
    {
        datasets-contributed: uint,
        analyses-completed: uint,
        total-earnings: uint,
        verification-status: bool
    }
)

(define-map shared-datasets
    {owner: principal, collaborator: principal, dataset-id: uint}
    {
        can-read: bool,
        can-analyze: bool,
        can-share: bool,
        shared-at: uint
    }
)

(define-map data-citations
    {citing-dataset: uint, cited-dataset: uint}
    {
        citation-count: uint,
        first-cited-at: uint
    }
)

;; Read-only functions
(define-read-only (get-dataset (dataset-id uint))
    (ok (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
)

(define-read-only (get-dataset-access (dataset-id uint) (researcher principal))
    (ok (map-get? dataset-access {dataset-id: dataset-id, researcher: researcher}))
)

(define-read-only (get-analysis-request (request-id uint))
    (ok (unwrap! (map-get? analysis-requests request-id) ERR-ANALYSIS-NOT-FOUND))
)

(define-read-only (get-researcher-reputation (researcher principal))
    (ok (default-to 
        {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
        (map-get? researcher-reputation researcher)
    ))
)

(define-read-only (has-dataset-access (dataset-id uint) (researcher principal))
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) false))
            (access-info (map-get? dataset-access {dataset-id: dataset-id, researcher: researcher}))
        )
        (or
            (is-eq (get owner dataset) researcher)
            (get is-public dataset)
            (match access-info
                access-data (> (get expires-at access-data) stacks-block-height)
                false
            )
        )
    )
)

(define-read-only (get-shared-access (owner principal) (collaborator principal) (dataset-id uint))
    (ok (map-get? shared-datasets {owner: owner, collaborator: collaborator, dataset-id: dataset-id}))
)

(define-read-only (get-platform-fee-percentage)
    (ok (var-get platform-fee-percentage))
)

(define-read-only (calculate-platform-fee (amount uint))
    (ok (/ (* amount (var-get platform-fee-percentage)) u10000))
)

(define-read-only (get-citation-info (citing-dataset uint) (cited-dataset uint))
    (ok (map-get? data-citations {citing-dataset: citing-dataset, cited-dataset: cited-dataset}))
)

;; Private functions
(define-private (is-valid-string (input (string-ascii 64)))
    (> (len input) u0)
)

(define-private (is-valid-utf8-string (input (string-utf8 500)))
    (> (len input) u0)
)

(define-private (is-valid-amount (amount uint))
    (>= amount (var-get min-data-price))
)

(define-private (is-valid-dataset-id (dataset-id uint))
    (and (> dataset-id u0) (<= dataset-id (var-get dataset-nonce)))
)

;; Public functions
(define-public (register-dataset 
    (data-hash (string-ascii 64))
    (metadata-uri (string-utf8 256))
    (data-type (string-ascii 50))
    (sample-count uint)
    (is-public bool)
    (access-price uint)
)
    (let
        (
            (dataset-id (+ (var-get dataset-nonce) u1))
            (validated-price access-price)
            (min-price (var-get min-data-price))
        )
        (asserts! (is-valid-string data-hash) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-utf8-string metadata-uri) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-string data-type) ERR-INVALID-PARAMETERS)
        (asserts! (> sample-count u0) ERR-INVALID-PARAMETERS)
        ;; Validate access-price for non-public datasets
        (asserts! (or is-public (>= validated-price min-price)) ERR-INVALID-PARAMETERS)
        (asserts! (or is-public (> validated-price u0)) ERR-INVALID-AMOUNT)
        
        (map-set datasets dataset-id {
            owner: tx-sender,
            data-hash: data-hash,
            metadata-uri: metadata-uri,
            data-type: data-type,
            sample-count: sample-count,
            created-at: stacks-block-height,
            is-public: is-public,
            access-price: validated-price,
            total-accesses: u0,
            is-verified: false
        })
        
        (map-set researcher-reputation tx-sender
            (merge 
                (default-to {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
                    (map-get? researcher-reputation tx-sender))
                {datasets-contributed: (+ (get datasets-contributed 
                    (default-to {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
                        (map-get? researcher-reputation tx-sender))) u1)}
            )
        )
        
        (var-set dataset-nonce dataset-id)
        (ok dataset-id)
    )
)

(define-public (request-dataset-access (dataset-id uint) (duration-blocks uint))
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
            (access-price (get access-price dataset))
            (platform-fee (/ (* access-price (var-get platform-fee-percentage)) u10000))
            (owner-payment (- access-price platform-fee))
        )
        (asserts! (not (is-eq tx-sender (get owner dataset))) ERR-INVALID-PARAMETERS)
        (asserts! (not (get is-public dataset)) ERR-INVALID-PARAMETERS)
        (asserts! (> duration-blocks u0) ERR-INVALID-PARAMETERS)
        (asserts! (is-none (map-get? dataset-access {dataset-id: dataset-id, researcher: tx-sender})) ERR-ALREADY-EXISTS)
        
        (try! (stx-transfer? owner-payment tx-sender (get owner dataset)))
        (try! (stx-transfer? platform-fee tx-sender contract-owner))
        
        (map-set dataset-access {dataset-id: dataset-id, researcher: tx-sender} {
            granted-at: stacks-block-height,
            expires-at: (+ stacks-block-height duration-blocks),
            access-count: u0,
            payment-made: access-price
        })
        
        (map-set datasets dataset-id
            (merge dataset {total-accesses: (+ (get total-accesses dataset) u1)})
        )
        
        (map-set researcher-reputation (get owner dataset)
            (merge
                (default-to {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
                    (map-get? researcher-reputation (get owner dataset)))
                {total-earnings: (+ (get total-earnings
                    (default-to {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
                        (map-get? researcher-reputation (get owner dataset)))) owner-payment)}
            )
        )
        
        (ok true)
    )
)

(define-public (submit-analysis-request 
    (dataset-id uint)
    (analysis-type (string-ascii 50))
    (parameters (string-utf8 500))
)
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
            (request-id (+ (var-get analysis-nonce) u1))
        )
        (asserts! (is-valid-string analysis-type) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-utf8-string parameters) ERR-INVALID-PARAMETERS)
        (asserts! (has-dataset-access dataset-id tx-sender) ERR-ACCESS-DENIED)
        
        (map-set analysis-requests request-id {
            requester: tx-sender,
            dataset-id: dataset-id,
            analysis-type: analysis-type,
            parameters: parameters,
            status: "pending",
            result-hash: none,
            requested-at: stacks-block-height,
            completed-at: none,
            analyst: none
        })
        
        (var-set analysis-nonce request-id)
        (ok request-id)
    )
)

(define-public (complete-analysis-request 
    (request-id uint)
    (result-hash (string-ascii 64))
)
    (let
        (
            (request (unwrap! (map-get? analysis-requests request-id) ERR-ANALYSIS-NOT-FOUND))
            (dataset (unwrap! (map-get? datasets (get dataset-id request)) ERR-DATASET-NOT-FOUND))
        )
        (asserts! (is-valid-string result-hash) ERR-INVALID-PARAMETERS)
        (asserts! (or 
            (is-eq tx-sender (get owner dataset))
            (is-eq tx-sender contract-owner)
        ) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status request) "pending") ERR-INVALID-STATUS)
        
        (map-set analysis-requests request-id
            (merge request {
                status: "completed",
                result-hash: (some result-hash),
                completed-at: (some stacks-block-height),
                analyst: (some tx-sender)
            })
        )
        
        (map-set researcher-reputation tx-sender
            (merge
                (default-to {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
                    (map-get? researcher-reputation tx-sender))
                {analyses-completed: (+ (get analyses-completed
                    (default-to {datasets-contributed: u0, analyses-completed: u0, total-earnings: u0, verification-status: false}
                        (map-get? researcher-reputation tx-sender))) u1)}
            )
        )
        
        (ok true)
    )
)

(define-public (share-dataset-with-collaborator
    (dataset-id uint)
    (collaborator principal)
    (can-read bool)
    (can-analyze bool)
    (can-share bool)
)
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
            (validated-collaborator collaborator)
        )
        (asserts! (is-eq tx-sender (get owner dataset)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq tx-sender validated-collaborator)) ERR-INVALID-RECIPIENT)
        (asserts! (is-standard validated-collaborator) ERR-INVALID-RECIPIENT)
        (asserts! (is-none (map-get? shared-datasets {owner: tx-sender, collaborator: validated-collaborator, dataset-id: dataset-id})) ERR-ALREADY-SHARED)
        
        (map-set shared-datasets {owner: tx-sender, collaborator: validated-collaborator, dataset-id: dataset-id} {
            can-read: can-read,
            can-analyze: can-analyze,
            can-share: can-share,
            shared-at: stacks-block-height
        })
        
        (ok true)
    )
)

(define-public (revoke-dataset-sharing
    (dataset-id uint)
    (collaborator principal)
)
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
            (validated-collaborator collaborator)
        )
        (asserts! (is-eq tx-sender (get owner dataset)) ERR-NOT-AUTHORIZED)
        (asserts! (is-standard validated-collaborator) ERR-INVALID-RECIPIENT)
        (asserts! (is-some (map-get? shared-datasets {owner: tx-sender, collaborator: validated-collaborator, dataset-id: dataset-id})) ERR-NOT-SHARED)
        
        (map-delete shared-datasets {owner: tx-sender, collaborator: validated-collaborator, dataset-id: dataset-id})
        (ok true)
    )
)

(define-public (update-dataset-visibility (dataset-id uint) (is-public bool))
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner dataset)) ERR-NOT-AUTHORIZED)
        
        (map-set datasets dataset-id
            (merge dataset {is-public: is-public})
        )
        (ok true)
    )
)

(define-public (update-access-price (dataset-id uint) (new-price uint))
    (let
        (
            (dataset (unwrap! (map-get? datasets dataset-id) ERR-DATASET-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner dataset)) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-amount new-price) ERR-INVALID-AMOUNT)
        
        (map-set datasets dataset-id
            (merge dataset {access-price: new-price})
        )
        (ok true)
    )
)

(define-public (verify-dataset (dataset-id uint))
    (let
        (
            (validated-id dataset-id)
            (dataset (unwrap! (map-get? datasets validated-id) ERR-DATASET-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-dataset-id validated-id) ERR-INVALID-PARAMETERS)
        
        (map-set datasets validated-id
            (merge dataset {is-verified: true})
        )
        (ok true)
    )
)

(define-public (cite-dataset (citing-dataset-id uint) (cited-dataset-id uint))
    (let
        (
            (citing-dataset (unwrap! (map-get? datasets citing-dataset-id) ERR-DATASET-NOT-FOUND))
            (cited-dataset (unwrap! (map-get? datasets cited-dataset-id) ERR-DATASET-NOT-FOUND))
            (existing-citation (map-get? data-citations {citing-dataset: citing-dataset-id, cited-dataset: cited-dataset-id}))
        )
        (asserts! (is-eq tx-sender (get owner citing-dataset)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq citing-dataset-id cited-dataset-id)) ERR-INVALID-PARAMETERS)
        
        (match existing-citation
            citation-data 
                (map-set data-citations {citing-dataset: citing-dataset-id, cited-dataset: cited-dataset-id}
                    (merge citation-data {citation-count: (+ (get citation-count citation-data) u1)})
                )
            (map-set data-citations {citing-dataset: citing-dataset-id, cited-dataset: cited-dataset-id} {
                citation-count: u1,
                first-cited-at: stacks-block-height
            })
        )
        
        (ok true)
    )
)

(define-public (update-platform-fee (new-fee-percentage uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-fee-percentage u1000) ERR-INVALID-PARAMETERS) ;; Max 10%
        (var-set platform-fee-percentage new-fee-percentage)
        (ok true)
    )
)

(define-public (update-min-data-price (new-min-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-min-price u0) ERR-INVALID-AMOUNT)
        (var-set min-data-price new-min-price)
        (ok true)
    )
)

(define-public (record-access-usage (dataset-id uint))
    (let
        (
            (validated-id dataset-id)
            (access-info (unwrap! (map-get? dataset-access {dataset-id: validated-id, researcher: tx-sender}) ERR-ACCESS-DENIED))
        )
        (asserts! (is-valid-dataset-id validated-id) ERR-INVALID-PARAMETERS)
        (asserts! (> (get expires-at access-info) stacks-block-height) ERR-ACCESS-DENIED)
        
        (map-set dataset-access {dataset-id: validated-id, researcher: tx-sender}
            (merge access-info {access-count: (+ (get access-count access-info) u1)})
        )
        (ok true)
    )
)