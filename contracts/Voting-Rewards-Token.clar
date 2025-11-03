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
(define-constant ERR-SELF-DELEGATION (err u108))
(define-constant ERR-DELEGATION-NOT-ALLOWED (err u109))
(define-constant ERR-COMMENT-NOT-FOUND (err u110))
(define-constant ERR-ALREADY-RATED (err u111))
(define-constant ERR-SELF-RATING (err u112))
(define-constant ERR-COMMENT-TOO-LONG (err u113))
(define-constant ERR-INVALID-RATING (err u114))

(define-data-var next-proposal-id uint u0)
(define-data-var token-name (string-ascii 32) "VoteRewardToken")
(define-data-var token-symbol (string-ascii 10) "VRT")
(define-data-var token-decimals uint u6)
(define-data-var total-supply uint u0)
(define-data-var next-comment-id uint u0)
(define-data-var comment-reward-amount uint u100000)
(define-data-var quorum-bps uint u1000)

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
        weighted-yes-votes: uint,
        weighted-no-votes: uint,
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
        weight: uint,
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

(define-map delegations
    { delegator: principal }
    {
        delegate: principal,
        active: bool,
    }
)

;; Comment system data maps
(define-map proposal-comments
    { comment-id: uint }
    {
        proposal-id: uint,
        commenter: principal,
        content: (string-utf8 500),
        block-height: uint,
        thumbs-up: uint,
        thumbs-down: uint,
        total-ratings: uint,
        reputation-score: uint,
    }
)

(define-map comment-ratings
    {
        comment-id: uint,
        rater: principal,
    }
    {
        rating: bool,
        block-height: uint,
    }
)

(define-map user-comment-stats
    { user: principal }
    {
        total-comments: uint,
        total-thumbs-up: uint,
        total-thumbs-down: uint,
        reputation-points: uint,
    }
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

(define-read-only (get-vote-weight
        (proposal-id uint)
        (voter principal)
    )
    (match (map-get? votes {
        proposal-id: proposal-id,
        voter: voter,
    })
        vote-data (some (get weight vote-data))
        none
    )
)

(define-read-only (get-voting-power (user principal))
    (let ((balance (ft-get-balance vote-reward-token user)))
        (if (> balance u0)
            balance
            u1
        )
    )
)

(define-read-only (get-delegation (delegator principal))
    (map-get? delegations { delegator: delegator })
)

(define-read-only (get-effective-delegate (user principal))
    (match (map-get? delegations { delegator: user })
        delegation-data (if (get active delegation-data)
            (some (get delegate delegation-data))
            none
        )
        none
    )
)

;; Comment system read-only functions
(define-read-only (get-comment (comment-id uint))
    (map-get? proposal-comments { comment-id: comment-id })
)

(define-read-only (get-comment-rating
        (comment-id uint)
        (rater principal)
    )
    (map-get? comment-ratings {
        comment-id: comment-id,
        rater: rater,
    })
)

(define-read-only (get-user-comment-stats (user principal))
    (default-to {
        total-comments: u0,
        total-thumbs-up: u0,
        total-thumbs-down: u0,
        reputation-points: u0,
    }
        (map-get? user-comment-stats { user: user })
    )
)

(define-read-only (get-next-comment-id)
    (var-get next-comment-id)
)

(define-read-only (has-rated-comment
        (comment-id uint)
        (rater principal)
    )
    (is-some (map-get? comment-ratings {
        comment-id: comment-id,
        rater: rater,
    }))
)

(define-read-only (get-comment-score (comment-id uint))
    (match (map-get? proposal-comments { comment-id: comment-id })
        comment-data (ok {
            thumbs-up: (get thumbs-up comment-data),
            thumbs-down: (get thumbs-down comment-data),
            total-ratings: (get total-ratings comment-data),
            net-score: (- (get thumbs-up comment-data) (get thumbs-down comment-data)),
            reputation-score: (get reputation-score comment-data),
        })
        ERR-COMMENT-NOT-FOUND
    )
)

(define-read-only (get-comment-reward-amount)
    (var-get comment-reward-amount)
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
            weighted-yes-votes: (get weighted-yes-votes proposal-data),
            weighted-no-votes: (get weighted-no-votes proposal-data),
            winner: (if (> (get yes-votes proposal-data) (get no-votes proposal-data))
                "yes"
                "no"
            ),
            weighted-winner: (if (> (get weighted-yes-votes proposal-data)
                    (get weighted-no-votes proposal-data)
                )
                "yes"
                "no"
            ),
        })
        ERR-INVALID-PROPOSAL
    )
)

(define-read-only (get-governance-params)
    (ok { quorum-bps: (var-get quorum-bps) })
)

(define-public (set-quorum-bps (new-bps uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-bps u10000) ERR-INVALID-AMOUNT)
        (var-set quorum-bps new-bps)
        (ok true)
    )
)

(define-read-only (get-proposal-turnout-weight (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal-data (ok (+ (get weighted-yes-votes proposal-data)
            (get weighted-no-votes proposal-data)
        ))
        ERR-INVALID-PROPOSAL
    )
)

(define-read-only (meets-quorum (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal-data (let (
                (turnout (+ (get weighted-yes-votes proposal-data)
                    (get weighted-no-votes proposal-data)
                ))
                (supply (ft-get-supply vote-reward-token))
                (bps (var-get quorum-bps))
                (lhs (* turnout u10000))
                (rhs (* supply bps))
            )
            (ok (>= lhs rhs))
        )
        ERR-INVALID-PROPOSAL
    )
)

(define-read-only (is-proposal-passing (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal-data (match (meets-quorum proposal-id)
            quorum-ok (ok (and quorum-ok (> (get weighted-yes-votes proposal-data)
                (get weighted-no-votes proposal-data)
            )))
            err-code (err err-code)
        )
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
            weighted-yes-votes: u0,
            weighted-no-votes: u0,
        })
        (var-set next-proposal-id (+ proposal-id u1))
        (ok proposal-id)
    )
)

(define-public (delegate-voting-power (delegate principal))
    (begin
        (asserts! (not (is-eq tx-sender delegate)) ERR-SELF-DELEGATION)
        (map-set delegations { delegator: tx-sender } {
            delegate: delegate,
            active: true,
        })
        (ok true)
    )
)

(define-public (revoke-delegation)
    (begin
        (map-set delegations { delegator: tx-sender } {
            delegate: tx-sender,
            active: false,
        })
        (ok true)
    )
)

(define-public (vote-as-delegate
        (proposal-id uint)
        (vote-choice bool)
        (delegator principal)
    )
    (let (
            (delegation (unwrap! (map-get? delegations { delegator: delegator })
                ERR-DELEGATION-NOT-ALLOWED
            ))
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id })
                ERR-INVALID-PROPOSAL
            ))
            (current-yes-votes (get yes-votes proposal))
            (current-no-votes (get no-votes proposal))
            (current-total-voters (get total-voters proposal))
            (current-weighted-yes-votes (get weighted-yes-votes proposal))
            (current-weighted-no-votes (get weighted-no-votes proposal))
            (reward-amount (get reward-per-vote proposal))
            (current-user-votes (get-user-vote-count delegator))
            (voter-balance (ft-get-balance vote-reward-token delegator))
            (vote-weight (if (> voter-balance u0)
                voter-balance
                u1
            ))
        )
        (asserts! (is-eq tx-sender (get delegate delegation)) ERR-NOT-AUTHORIZED)
        (asserts! (get active delegation) ERR-DELEGATION-NOT-ALLOWED)
        (asserts! (is-proposal-active proposal-id) ERR-PROPOSAL-ENDED)
        (asserts! (not (has-voted proposal-id delegator)) ERR-ALREADY-VOTED)

        (map-set votes {
            proposal-id: proposal-id,
            voter: delegator,
        } {
            vote: vote-choice,
            block-height: stacks-block-height,
            weight: vote-weight,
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
                weighted-yes-votes: (if vote-choice
                    (+ current-weighted-yes-votes vote-weight)
                    current-weighted-yes-votes
                ),
                weighted-no-votes: (if vote-choice
                    current-weighted-no-votes
                    (+ current-weighted-no-votes vote-weight)
                ),
                total-voters: (+ current-total-voters u1),
            })
        )

        (map-set user-vote-count { user: delegator } { count: (+ current-user-votes u1) })

        (and
            (> reward-amount u0)
            (try! (ft-mint? vote-reward-token reward-amount delegator))
        )

        (ok true)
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
            (current-weighted-yes-votes (get weighted-yes-votes proposal))
            (current-weighted-no-votes (get weighted-no-votes proposal))
            (reward-amount (get reward-per-vote proposal))
            (current-user-votes (get-user-vote-count tx-sender))
            (voter-balance (ft-get-balance vote-reward-token tx-sender))
            (vote-weight (if (> voter-balance u0)
                voter-balance
                u1
            ))
        )
        (asserts! (is-proposal-active proposal-id) ERR-PROPOSAL-ENDED)
        (asserts! (not (has-voted proposal-id tx-sender)) ERR-ALREADY-VOTED)

        (map-set votes {
            proposal-id: proposal-id,
            voter: tx-sender,
        } {
            vote: vote-choice,
            block-height: stacks-block-height,
            weight: vote-weight,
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
                weighted-yes-votes: (if vote-choice
                    (+ current-weighted-yes-votes vote-weight)
                    current-weighted-yes-votes
                ),
                weighted-no-votes: (if vote-choice
                    current-weighted-no-votes
                    (+ current-weighted-no-votes vote-weight)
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

;; Comment system public functions
(define-public (add-comment
        (proposal-id uint)
        (content (string-utf8 500))
    )
    (let (
            (comment-id (var-get next-comment-id))
            (current-stats (get-user-comment-stats tx-sender))
            (reward-amount (var-get comment-reward-amount))
        )
        (asserts! (is-some (map-get? proposals { proposal-id: proposal-id }))
            ERR-INVALID-PROPOSAL
        )
        (asserts! (<= (len content) u500) ERR-COMMENT-TOO-LONG)
        (asserts! (> (len content) u0) ERR-INVALID-AMOUNT)

        (map-set proposal-comments { comment-id: comment-id } {
            proposal-id: proposal-id,
            commenter: tx-sender,
            content: content,
            block-height: stacks-block-height,
            thumbs-up: u0,
            thumbs-down: u0,
            total-ratings: u0,
            reputation-score: u0,
        })

        (map-set user-comment-stats { user: tx-sender }
            (merge current-stats { total-comments: (+ (get total-comments current-stats) u1) })
        )

        (var-set next-comment-id (+ comment-id u1))

        ;; Reward user for commenting
        (and
            (> reward-amount u0)
            (try! (ft-mint? vote-reward-token reward-amount tx-sender))
        )

        (ok comment-id)
    )
)

(define-public (rate-comment
        (comment-id uint)
        (rating bool)
    )
    (let (
            (comment-data (unwrap! (map-get? proposal-comments { comment-id: comment-id })
                ERR-COMMENT-NOT-FOUND
            ))
            (commenter (get commenter comment-data))
            (current-commenter-stats (get-user-comment-stats commenter))
            (current-rater-stats (get-user-comment-stats tx-sender))
            (current-thumbs-up (get thumbs-up comment-data))
            (current-thumbs-down (get thumbs-down comment-data))
            (current-total-ratings (get total-ratings comment-data))
            (current-reputation-score (get reputation-score comment-data))
        )
        (asserts! (not (is-eq tx-sender commenter)) ERR-SELF-RATING)
        (asserts! (not (has-rated-comment comment-id tx-sender))
            ERR-ALREADY-RATED
        )

        ;; Record the rating
        (map-set comment-ratings {
            comment-id: comment-id,
            rater: tx-sender,
        } {
            rating: rating,
            block-height: stacks-block-height,
        })

        ;; Update comment statistics
        (map-set proposal-comments { comment-id: comment-id }
            (merge comment-data {
                thumbs-up: (if rating
                    (+ current-thumbs-up u1)
                    current-thumbs-up
                ),
                thumbs-down: (if rating
                    current-thumbs-down
                    (+ current-thumbs-down u1)
                ),
                total-ratings: (+ current-total-ratings u1),
                reputation-score: (if rating
                    (+ current-reputation-score u10)
                    (if (> current-reputation-score u5)
                        (- current-reputation-score u5)
                        u0
                    )
                ),
            })
        )

        ;; Update commenter's statistics
        (map-set user-comment-stats { user: commenter }
            (merge current-commenter-stats {
                total-thumbs-up: (if rating
                    (+ (get total-thumbs-up current-commenter-stats) u1)
                    (get total-thumbs-up current-commenter-stats)
                ),
                total-thumbs-down: (if rating
                    (get total-thumbs-down current-commenter-stats)
                    (+ (get total-thumbs-down current-commenter-stats) u1)
                ),
                reputation-points: (if rating
                    (+ (get reputation-points current-commenter-stats) u10)
                    (if (> (get reputation-points current-commenter-stats) u5)
                        (- (get reputation-points current-commenter-stats) u5)
                        (get reputation-points current-commenter-stats)
                    )
                ),
            })
        )

        ;; Reward the commenter for receiving a positive rating
        (and
            rating
            (try! (ft-mint? vote-reward-token u50000 commenter))
        )

        (ok true)
    )
)

(define-public (set-comment-reward-amount (new-amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> new-amount u0) ERR-INVALID-AMOUNT)
        (var-set comment-reward-amount new-amount)
        (ok true)
    )
)

(define-public (claim-reputation-milestone-reward (milestone uint))
    (let (
            (user-stats (get-user-comment-stats tx-sender))
            (reputation-points (get reputation-points user-stats))
            (reward-amount (* milestone u250000))
        )
        (asserts! (> milestone u0) ERR-INVALID-AMOUNT)
        (asserts! (<= milestone u10) ERR-INVALID-AMOUNT)
        (asserts! (>= reputation-points (* milestone u100))
            ERR-INSUFFICIENT-BALANCE
        )

        (try! (ft-mint? vote-reward-token reward-amount tx-sender))
        (ok reward-amount)
    )
)
