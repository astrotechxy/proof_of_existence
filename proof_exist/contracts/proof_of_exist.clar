;; title: proof_of_exist
;; version: 2.0.0
;; summary: A Proof of Existence notary service on the Stacks blockchain
;; description: This contract allows users to notarize documents by storing their hashes
;;              on the blockchain, proving the document existed at a specific block height
;;              without revealing the actual content.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant ERR_ALREADY_NOTARIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_NOT_AUTHORIZED (err u102))
(define-constant ERR_ALREADY_REVOKED (err u103))
(define-constant ERR_INVALID_METADATA (err u104))

(define-constant MAX_METADATA_LENGTH u256)

;; data vars
;;
(define-data-var total-notarizations uint u0)

;; data maps
;;
;; Maps document hashes to their notarization details
(define-map documents
    { hash: (buff 32) }
    {
        owner: principal,
        notarized-at: uint,
        revoked: bool,
        metadata: (optional (string-ascii 256))
    }
)

;; Track all documents notarized by a user
(define-map user-documents
    { user: principal, index: uint }
    { hash: (buff 32) }
)

;; Track the count of documents per user
(define-map user-document-count
    { user: principal }
    { count: uint }
)

;; public functions
;;

;; Notarize a document by storing its hash on the blockchain
;; @param document-hash: A 32-byte hash of the document (e.g., SHA256)
;; @returns (ok true) on success, or an error if already notarized
(define-public (notarize (document-hash (buff 32)))
    (notarize-with-metadata document-hash none)
)

;; Notarize a document with optional metadata
;; @param document-hash: A 32-byte hash of the document (e.g., SHA256)
;; @param metadata: Optional string metadata (max 256 chars) like filename, description, etc.
;; @returns (ok true) on success, or an error if already notarized or invalid metadata
(define-public (notarize-with-metadata (document-hash (buff 32)) (metadata (optional (string-ascii 256))))
    (let
        (
            (existing-doc (map-get? documents { hash: document-hash }))
            (user-count (default-to u0 (get count (map-get? user-document-count { user: tx-sender }))))
        )
        ;; Check if document hash already exists
        (asserts! (is-none existing-doc) ERR_ALREADY_NOTARIZED)

        ;; Validate metadata length if provided
        (asserts!
            (match metadata
                meta-value (>= MAX_METADATA_LENGTH (len meta-value))
                true
            )
            ERR_INVALID_METADATA
        )

        ;; Store the document hash with owner and block height
        (map-set documents
            { hash: document-hash }
            {
                owner: tx-sender,
                notarized-at: stacks-block-height,
                revoked: false,
                metadata: metadata
            }
        )

        ;; Track document in user's list
        (map-set user-documents
            { user: tx-sender, index: user-count }
            { hash: document-hash }
        )

        ;; Update user document count
        (map-set user-document-count
            { user: tx-sender }
            { count: (+ user-count u1) }
        )

        ;; Increment total notarizations
        (var-set total-notarizations (+ (var-get total-notarizations) u1))

        ;; Emit event
        (print {
            event: "notarize",
            hash: document-hash,
            owner: tx-sender,
            block: stacks-block-height,
            metadata: metadata
        })

        (ok true)
    )
)

;; Transfer ownership of a notarized document to another principal
;; @param document-hash: The hash of the document to transfer
;; @param new-owner: The principal to transfer ownership to
;; @returns (ok true) on success
(define-public (transfer-ownership (document-hash (buff 32)) (new-owner principal))
    (let
        (
            (doc-info (unwrap! (map-get? documents { hash: document-hash }) ERR_NOT_FOUND))
        )
        ;; Only current owner can transfer
        (asserts! (is-eq (get owner doc-info) tx-sender) ERR_NOT_AUTHORIZED)

        ;; Cannot transfer revoked documents
        (asserts! (not (get revoked doc-info)) ERR_ALREADY_REVOKED)

        ;; Update owner
        (map-set documents
            { hash: document-hash }
            (merge doc-info { owner: new-owner })
        )

        ;; Emit event
        (print {
            event: "transfer",
            hash: document-hash,
            from: tx-sender,
            to: new-owner,
            block: stacks-block-height
        })

        (ok true)
    )
)

;; Revoke/invalidate a notarized document
;; @param document-hash: The hash of the document to revoke
;; @returns (ok true) on success
(define-public (revoke (document-hash (buff 32)))
    (let
        (
            (doc-info (unwrap! (map-get? documents { hash: document-hash }) ERR_NOT_FOUND))
        )
        ;; Only owner can revoke
        (asserts! (is-eq (get owner doc-info) tx-sender) ERR_NOT_AUTHORIZED)

        ;; Check not already revoked
        (asserts! (not (get revoked doc-info)) ERR_ALREADY_REVOKED)

        ;; Mark as revoked
        (map-set documents
            { hash: document-hash }
            (merge doc-info { revoked: true })
        )

        ;; Emit event
        (print {
            event: "revoke",
            hash: document-hash,
            owner: tx-sender,
            block: stacks-block-height
        })

        (ok true)
    )
)

;; Batch notarize multiple documents at once
;; @param document-hashes: List of up to 10 document hashes
;; @returns (ok uint) with count of successfully notarized documents
(define-public (batch-notarize (document-hashes (list 10 (buff 32))))
    (ok (fold batch-notarize-helper document-hashes u0))
)

;; Helper function for batch notarization
(define-private (batch-notarize-helper (document-hash (buff 32)) (success-count uint))
    (match (notarize document-hash)
        success (+ success-count u1)
        error success-count
    )
)

;; read only functions
;;

;; Get the notarization details for a document hash
;; @param document-hash: The 32-byte hash to look up
;; @returns (some {...}) with owner, notarized-at, revoked status, and metadata, or none if not found
(define-read-only (get-document (document-hash (buff 32)))
    (map-get? documents { hash: document-hash })
)

;; Verify if a document hash exists and is not revoked
;; @param document-hash: The 32-byte hash to verify
;; @returns (some true) if exists and active, (some false) if revoked, none if not found
(define-read-only (verify-document (document-hash (buff 32)))
    (match (map-get? documents { hash: document-hash })
        doc-info (some (not (get revoked doc-info)))
        none
    )
)

;; Check if a specific principal is the owner of a notarized document
;; @param document-hash: The 32-byte hash to check
;; @param claimed-owner: The principal to verify as owner
;; @returns true if the claimed-owner owns the document, false otherwise
(define-read-only (is-document-owner (document-hash (buff 32)) (claimed-owner principal))
    (match (map-get? documents { hash: document-hash })
        doc-info (is-eq (get owner doc-info) claimed-owner)
        false
    )
)

;; Check if a document is revoked
;; @param document-hash: The 32-byte hash to check
;; @returns true if revoked, false if active or not found
(define-read-only (is-revoked (document-hash (buff 32)))
    (match (map-get? documents { hash: document-hash })
        doc-info (get revoked doc-info)
        false
    )
)

;; Get the total number of notarizations in the system
;; @returns uint: Total count of notarized documents
(define-read-only (get-total-notarizations)
    (var-get total-notarizations)
)

;; Get the number of documents notarized by a specific user
;; @param user: The principal to check
;; @returns uint: Count of documents notarized by the user
(define-read-only (get-user-document-count (user principal))
    (default-to u0 (get count (map-get? user-document-count { user: user })))
)

;; Get a specific document hash from a user's list by index
;; @param user: The principal who owns the document
;; @param index: The index in the user's document list (0-based)
;; @returns (optional (buff 32)): The document hash at that index, or none
(define-read-only (get-user-document-at-index (user principal) (index uint))
    (get hash (map-get? user-documents { user: user, index: index }))
)

;; Verify document and get full details in one call
;; @param document-hash: The 32-byte hash to verify
;; @returns (optional {...}): Full document info if exists and not revoked, none otherwise
(define-read-only (verify-and-get-document (document-hash (buff 32)))
    (match (map-get? documents { hash: document-hash })
        doc-info (if (get revoked doc-info)
            none
            (some doc-info)
        )
        none
    )
)

;; private functions
;;

