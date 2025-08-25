;; cryptographic-steward-protocol
;; Facilitates encrypted information custody with granular access governance and verified operator authentication protocols

(define-constant FORBIDDEN_VAULT_ACCESS_ONLY (err u300))
(define-constant FORBIDDEN_OPERATOR_CREDENTIALS (err u306))
(define-constant FORBIDDEN_PERMISSION_DENIED (err u308))
(define-constant FORBIDDEN_CATEGORY_PARAMETERS (err u307))
(define-constant FORBIDDEN_SIZE_PARAMETERS (err u304))
(define-constant FORBIDDEN_RECORD_MISSING (err u301))
(define-constant FORBIDDEN_RECORD_EXISTS (err u302))
(define-constant FORBIDDEN_METADATA_FORMAT (err u303))
(define-constant FORBIDDEN_VERIFICATION_FAILURE (err u305))

(define-constant protocol-administrator tx-sender)

(define-data-var global-record-index uint u0)

(define-map access-control-matrix
  { record-key: uint, accessor-principal: principal }
  { permission-granted: bool }
)

(define-map quantum-vault-storage
  { record-key: uint }
  {
    entity-metadata: (string-ascii 64),
    operator-principal: principal,
    data-payload-size: uint,
    genesis-block-height: uint,
    contextual-notes: (string-ascii 128),
    taxonomy-labels: (list 10 (string-ascii 32))
  }
)

(define-private (verify-taxonomy-label (single-label (string-ascii 32)))
  (and 
    (> (len single-label) u0)
    (< (len single-label) u33)
  )
)

(define-private (verify-taxonomy-collection (label-array (list 10 (string-ascii 32))))
  (and
    (> (len label-array) u0)
    (<= (len label-array) u10)
    (is-eq (len (filter verify-taxonomy-label label-array)) (len label-array))
  )
)

(define-private (confirm-record-presence (record-key uint))
  (is-some (map-get? quantum-vault-storage { record-key: record-key }))
)

(define-private (validate-operator-ownership (record-key uint) (operator-principal principal))
  (match (map-get? quantum-vault-storage { record-key: record-key })
    record-info (is-eq (get operator-principal record-info) operator-principal)
    false
  )
)

(define-private (extract-payload-size (record-key uint))
  (default-to u0
    (get data-payload-size
      (map-get? quantum-vault-storage { record-key: record-key })
    )
  )
)

(define-public (establish-quantum-record 
  (entity-metadata (string-ascii 64))
  (data-payload-size uint)
  (contextual-notes (string-ascii 128))
  (taxonomy-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (record-key (+ (var-get global-record-index) u1))
    )
    (asserts! (> (len entity-metadata) u0) FORBIDDEN_METADATA_FORMAT)
    (asserts! (< (len entity-metadata) u65) FORBIDDEN_METADATA_FORMAT)

    (asserts! (> data-payload-size u0) FORBIDDEN_SIZE_PARAMETERS)
    (asserts! (< data-payload-size u1000000000) FORBIDDEN_SIZE_PARAMETERS)

    (asserts! (> (len contextual-notes) u0) FORBIDDEN_METADATA_FORMAT)
    (asserts! (< (len contextual-notes) u129) FORBIDDEN_METADATA_FORMAT)

    (asserts! (verify-taxonomy-collection taxonomy-labels) FORBIDDEN_CATEGORY_PARAMETERS)

    (map-insert quantum-vault-storage
      { record-key: record-key }
      {
        entity-metadata: entity-metadata,
        operator-principal: tx-sender,
        data-payload-size: data-payload-size,
        genesis-block-height: block-height,
        contextual-notes: contextual-notes,
        taxonomy-labels: taxonomy-labels
      }
    )

    (map-insert access-control-matrix
      { record-key: record-key, accessor-principal: tx-sender }
      { permission-granted: true }
    )

    (var-set global-record-index record-key)
    (ok record-key)
  )
)

(define-public (transform-quantum-record 
  (record-key uint)
  (updated-entity-metadata (string-ascii 64))
  (updated-payload-size uint)
  (updated-contextual-notes (string-ascii 128))
  (updated-taxonomy-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (existing-record (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (asserts! (confirm-record-presence record-key) FORBIDDEN_RECORD_MISSING)
    (asserts! (is-eq (get operator-principal existing-record) tx-sender) FORBIDDEN_VERIFICATION_FAILURE)

    (asserts! (> (len updated-entity-metadata) u0) FORBIDDEN_METADATA_FORMAT)
    (asserts! (< (len updated-entity-metadata) u65) FORBIDDEN_METADATA_FORMAT)

    (asserts! (> updated-payload-size u0) FORBIDDEN_SIZE_PARAMETERS)
    (asserts! (< updated-payload-size u1000000000) FORBIDDEN_SIZE_PARAMETERS)

    (asserts! (> (len updated-contextual-notes) u0) FORBIDDEN_METADATA_FORMAT)
    (asserts! (< (len updated-contextual-notes) u129) FORBIDDEN_METADATA_FORMAT)

    (asserts! (verify-taxonomy-collection updated-taxonomy-labels) FORBIDDEN_CATEGORY_PARAMETERS)

    (map-set quantum-vault-storage
      { record-key: record-key }
      (merge existing-record { 
        entity-metadata: updated-entity-metadata, 
        data-payload-size: updated-payload-size, 
        contextual-notes: updated-contextual-notes, 
        taxonomy-labels: updated-taxonomy-labels 
      })
    )
    (ok true)
  )
)

(define-public (transfer-operator-authority (record-key uint) (successor-operator-principal principal))
  (let
    (
      (existing-record (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (asserts! (confirm-record-presence record-key) FORBIDDEN_RECORD_MISSING)
    (asserts! (is-eq (get operator-principal existing-record) tx-sender) FORBIDDEN_VERIFICATION_FAILURE)

    (map-set quantum-vault-storage
      { record-key: record-key }
      (merge existing-record { operator-principal: successor-operator-principal })
    )
    (ok true)
  )
)

(define-public (query-global-record-total)
  (ok (var-get global-record-index))
)

(define-public (extract-record-taxonomy (record-key uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (ok (get taxonomy-labels record-info))
  )
)

(define-public (extract-record-operator (record-key uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (ok (get operator-principal record-info))
  )
)

(define-public (extract-genesis-timestamp (record-key uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (ok (get genesis-block-height record-info))
  )
)

(define-public (extract-payload-dimensions (record-key uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (ok (get data-payload-size record-info))
  )
)

(define-public (extract-contextual-metadata (record-key uint))
  (let
    (
      (record-info (unwrap! (map-get? quantum-vault-storage { record-key: record-key }) FORBIDDEN_RECORD_MISSING))
    )
    (ok (get contextual-notes record-info))
  )
)

(define-public (validate-accessor-permissions (record-key uint) (accessor-principal principal))
  (let
    (
      (permission-record (unwrap! (map-get? access-control-matrix { record-key: record-key, accessor-principal: accessor-principal }) FORBIDDEN_PERMISSION_DENIED))
    )
    (ok (get permission-granted permission-record))
  )
)

