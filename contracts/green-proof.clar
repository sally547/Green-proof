;; ------------------------------------------------
;; Contract: green-proof
;; Trustless On-Chain Environmental Impact Proof System
;; ------------------------------------------------

(define-constant ERR_NOT_ADMIN (err u100))
(define-constant ERR_NOT_APPROVED (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_REVOKED (err u103))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Approved environmental organizations
(define-map organizations
  { org: principal }
  { approved: bool })

;; Registered eco-projects
(define-map projects
  { id: uint }
  { org: principal,
    title: (string-ascii 50),
    description: (string-ascii 200) })

(define-data-var project-counter uint u0)

;; Proof certificates (soulbound)
(define-map proofs
  { id: uint }
  { project-id: uint,
    contributor: principal,
    org: principal,
    details: (string-ascii 100),
    revoked: bool })

(define-data-var proof-counter uint u0)

;; ------------------------------
;; Admin Functions
;; ------------------------------

;; Approve an organization
(define-public (approve-org (org principal))
  (if (is-eq tx-sender (var-get contract-owner))
    (begin
      (map-set organizations { org: org } { approved: true })
      (ok true))
    ERR_NOT_ADMIN))

;; Revoke an organization
(define-public (revoke-org (org principal))
  (if (is-eq tx-sender (var-get contract-owner))
    (begin
      (map-set organizations { org: org } { approved: false })
      (ok true))
    ERR_NOT_ADMIN))

;; ------------------------------
;; Project Functions
;; ------------------------------

;; Register a new eco-project
(define-public (register-project (title (string-ascii 50)) (description (string-ascii 200)))
  (let ((org (map-get? organizations { org: tx-sender })))
    (if (is-some org)
      (if (get approved (unwrap! org ERR_NOT_APPROVED))
        (begin
          (var-set project-counter (+ (var-get project-counter) u1))
          (map-set projects { id: (var-get project-counter) }
            { org: tx-sender, title: title, description: description })
          (ok (var-get project-counter)))
        ERR_NOT_APPROVED)
      ERR_NOT_APPROVED)))

;; ------------------------------
;; Proof Functions
;; ------------------------------

;; Issue proof certificate (only approved orgs)
(define-public (issue-proof (project-id uint) (contributor principal) (details (string-ascii 100)))
  (let ((org (map-get? organizations { org: tx-sender }))
        (proj (map-get? projects { id: project-id })))
    (if (and (is-some org) (is-some proj))
      (if (get approved (unwrap! org ERR_NOT_APPROVED))
        (begin
          (var-set proof-counter (+ (var-get proof-counter) u1))
          (map-set proofs { id: (var-get proof-counter) }
            { project-id: project-id,
              contributor: contributor,
              org: tx-sender,
              details: details,
              revoked: false })
          (ok (var-get proof-counter)))
        ERR_NOT_APPROVED)
      ERR_NOT_FOUND)))

;; Revoke a proof (org only)
(define-public (revoke-proof (proof-id uint))
  (let ((p (map-get? proofs { id: proof-id })))
    (match p
      cert (if (is-eq tx-sender (get org cert))
              (begin
                (map-set proofs { id: proof-id }
                  { project-id: (get project-id cert),
                    contributor: (get contributor cert),
                    org: (get org cert),
                    details: (get details cert),
                    revoked: true })
                (ok true))
              ERR_NOT_APPROVED)
      ERR_NOT_FOUND)))

;; ------------------------------
;; Read-Only Functions
;; ------------------------------

(define-read-only (get-project (id uint))
  (map-get? projects { id: id }))

(define-read-only (get-proof (id uint))
  (map-get? proofs { id: id }))

(define-read-only (verify-proof (id uint))
  (let ((p (map-get? proofs { id: id })))
    (match p
      cert (if (not (get revoked cert))
              (ok { project-id: (get project-id cert),
                    contributor: (get contributor cert),
                    org: (get org cert),
                    details: (get details cert) })
              ERR_REVOKED)
      ERR_NOT_FOUND)))
