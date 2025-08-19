(define-fungible-token vote-reward-token)

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PROPOSAL (err u101))
(define-constant ERR-ALREADY-VOTED (err u102))
(define-constant ERR-PROPOSAL-ENDED (err u103))
(define-constant ERR-PROPOSAL-NOT-ENDED (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-PROPOSAL-EXISTS (err u107))

(define-data-var next-proposal-id uint u0)
(define-data-var token-name (string-ascii 32) "VoteRewardToken")
(define-data-var token-symbol (string-ascii 10) "VRT")
(define-data-var token-decimals uint u6)
(define-data-var total-supply uint u0)

(define-map proposals
    { proposal-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        creator: principal,
        start-block: uint,
        end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        total-voters: uint,
        reward-per-vote: uint,
        status: (string-ascii 20),
    }
)

(define-map votes
    {
        proposal-id: uint,
        voter: principal,
    }
    {
        vote: bool,
        block-height: uint,
    }
)

(define-map user-balances
    { user: principal }
    { balance: uint }
)

(define-map user-vote-count
    { user: principal }
    { count: uint }
)

(define-read-only (get-name)
    (ok (var-get token-name))
)

(define-read-only (get-symbol)
    (ok (var-get token-symbol))
)

(define-read-only (get-decimals)
    (ok (var-get token-decimals))
)

(define-read-only (get-total-supply)
    (ok (ft-get-supply vote-reward-token))
)

(define-read-only (get-balance (user principal))
    (ok (ft-get-balance vote-reward-token user))
)

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote
        (proposal-id uint)
        (voter principal)
    )
    (map-get? votes {
        proposal-id: proposal-id,
        voter: voter,
    })
)

(define-read-only (get-user-vote-count (user principal))
    (default-to u0 (get count (map-get? user-vote-count { user: user })))
)

(define-read-only (get-next-proposal-id)
    (var-get next-proposal-id)
)

(define-read-only (has-voted
        (proposal-id uint)
        (voter principal)
    )
    (is-some (map-get? votes {
        proposal-id: proposal-id,
        voter: voter,
    }))
)

(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal-data (and
            (>= stacks-block-height (get start-block proposal-data))
            (<= stacks-block-height (get end-block proposal-data))
        )
        false
    )
)

(define-read-only (get-proposal-results (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal-data (ok {
            yes-votes: (get yes-votes proposal-data),
            no-votes: (get no-votes proposal-data),
            total-voters: (get total-voters proposal-data),
            winner: (if (> (get yes-votes proposal-data) (get no-votes proposal-data))
                "yes"
                "no"
            ),
        })
        ERR-INVALID-PROPOSAL
    )
)

(define-public (transfer
        (amount uint)
        (sender principal)
        (recipient principal)
        (memo (optional (buff 34)))
    )
    (begin
        (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender CONTRACT-OWNER))
            ERR-NOT-AUTHORIZED
        )
        (ft-transfer? vote-reward-token amount sender recipient)
    )
)

(define-public (mint-tokens
        (amount uint)
        (recipient principal)
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (var-set total-supply (+ (var-get total-supply) amount))
        (ft-mint? vote-reward-token amount recipient)
    )
)

(define-public (burn-tokens (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (ft-get-balance vote-reward-token tx-sender) amount)
            ERR-INSUFFICIENT-BALANCE
        )
        (var-set total-supply (- (var-get total-supply) amount))
        (ft-burn? vote-reward-token amount tx-sender)
    )
)

(define-public (create-proposal
        (title (string-ascii 100))
        (description (string-ascii 500))
        (duration uint)
        (reward-per-vote uint)
    )
    (let (
            (proposal-id (var-get next-proposal-id))
            (start-block stacks-block-height)
            (end-block (+ stacks-block-height duration))
        )
        (asserts! (> duration u0) ERR-INVALID-AMOUNT)
        (asserts! (> reward-per-vote u0) ERR-INVALID-AMOUNT)
        (asserts! (is-none (map-get? proposals { proposal-id: proposal-id }))
            ERR-PROPOSAL-EXISTS
        )

        (map-set proposals { proposal-id: proposal-id } {
            title: title,
            description: description,
            creator: tx-sender,
            start-block: start-block,
            end-block: end-block,
            yes-votes: u0,
            no-votes: u0,
            total-voters: u0,
            reward-per-vote: reward-per-vote,
            status: "active",
        })
        (var-set next-proposal-id (+ proposal-id u1))
        (ok proposal-id)
    )
)

(define-public (vote
        (proposal-id uint)
        (vote-choice bool)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                ERR-INVALID-PROPOSAL
            ))
            (current-yes-votes (get yes-votes proposal))
            (current-no-votes (get no-votes proposal))
            (current-total-voters (get total-voters proposal))
            (reward-amount (get reward-per-vote proposal))
            (current-user-votes (get-user-vote-count tx-sender))
        )
        (asserts! (is-proposal-active proposal-id) ERR-PROPOSAL-ENDED)
        (asserts! (not (has-voted proposal-id tx-sender)) ERR-ALREADY-VOTED)

        (map-set votes {
            proposal-id: proposal-id,
            voter: tx-sender,
        } {
            vote: vote-choice,
            block-height: stacks-block-height,
        })

        (map-set proposals { proposal-id: proposal-id }
            (merge proposal {
                yes-votes: (if vote-choice
                    (+ current-yes-votes u1)
                    current-yes-votes
                ),
                no-votes: (if vote-choice
                    current-no-votes
                    (+ current-no-votes u1)
                ),
                total-voters: (+ current-total-voters u1),
            })
        )

        (map-set user-vote-count { user: tx-sender } { count: (+ current-user-votes u1) })

        (and
            (> reward-amount u0)
            (try! (ft-mint? vote-reward-token reward-amount tx-sender))
        )

        (ok true)
    )
)

(define-public (finalize-proposal (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
            ERR-INVALID-PROPOSAL
        )))
        (asserts! (>= stacks-block-height (get end-block proposal))
            ERR-PROPOSAL-NOT-ENDED
        )
        (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-ENDED)

        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { status: "finalized" })
        )
        (ok true)
    )
)

(define-public (distribute-bonus-rewards
        (proposal-id uint)
        (bonus-amount uint)
    )
    (let (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                ERR-INVALID-PROPOSAL
            ))
            (total-voters (get total-voters proposal))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status proposal) "finalized") ERR-PROPOSAL-ENDED)
        (asserts! (> total-voters u0) ERR-INVALID-AMOUNT)
        (asserts! (> bonus-amount u0) ERR-INVALID-AMOUNT)

        (try! (ft-mint? vote-reward-token (* bonus-amount total-voters) CONTRACT-OWNER))
        (ok true)
    )
)

(define-public (claim-voting-milestone-reward (milestone uint))
    (let (
            (user-votes (get-user-vote-count tx-sender))
            (reward-amount (* milestone u1000000))
        )
        (asserts! (>= user-votes milestone) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> milestone u0) ERR-INVALID-AMOUNT)

        (try! (ft-mint? vote-reward-token reward-amount tx-sender))
        (ok reward-amount)
    )
)

(define-public (emergency-pause (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
            ERR-INVALID-PROPOSAL
        )))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        (map-set proposals { proposal-id: proposal-id }
            (merge proposal { status: "paused" })
        )
        (ok true)
    )
)

(define-public (set-token-metadata
        (new-name (string-ascii 32))
        (new-symbol (string-ascii 10))
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set token-name new-name)
        (var-set token-symbol new-symbol)
        (ok true)
    )
)
