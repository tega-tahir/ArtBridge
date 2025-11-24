;; title: ArtBridge
;; version: 1.0.0
;; summary: AMM pool for trading tokenized Bitcoin NFTs against Stacks digital assets
;; description: An automated market maker implementing constant product formula (x * y = k)
;;              for facilitating cross-chain asset derivatives trading

;; traits
;;

;; token definitions
;; SIP-010 trait for fungible token compatibility
(define-trait sip010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
  )
)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-slippage-too-high (err u104))
(define-constant err-insufficient-liquidity (err u105))
(define-constant err-pool-not-initialized (err u106))
(define-constant err-pool-already-initialized (err u107))
(define-constant err-zero-amount (err u108))
(define-constant err-invalid-pair (err u109))

;; Fee basis points (0.3% = 30 basis points)
(define-constant fee-basis-points u30)
(define-constant basis-points-scale u10000)

;; Minimum liquidity locked forever
(define-constant minimum-liquidity u1000)

;; data vars
;;
(define-data-var pool-initialized bool false)
(define-data-var reserve-btc-nft uint u0)
(define-data-var reserve-stx uint u0)
(define-data-var total-liquidity-tokens uint u0)
(define-data-var protocol-fee-accumulated-btc uint u0)
(define-data-var protocol-fee-accumulated-stx uint u0)

;; data maps
;;
(define-map liquidity-providers principal uint)
(define-map user-last-interaction principal uint)

;; public functions
;;

;; Initialize the liquidity pool with initial reserves
(define-public (initialize-pool (initial-btc-nft uint) (initial-stx uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (var-get pool-initialized) false) err-pool-already-initialized)
    (asserts! (> initial-btc-nft u0) err-zero-amount)
    (asserts! (> initial-stx u0) err-zero-amount)

    ;; Calculate initial liquidity tokens using geometric mean
    (let ((initial-liquidity (sqrt-custom (* initial-btc-nft initial-stx))))
      (asserts! (>= initial-liquidity minimum-liquidity) err-insufficient-liquidity)

      ;; Set reserves
      (var-set reserve-btc-nft initial-btc-nft)
      (var-set reserve-stx initial-stx)

      ;; Mint liquidity tokens (lock minimum liquidity forever)
      (var-set total-liquidity-tokens initial-liquidity)
      (map-set liquidity-providers tx-sender (- initial-liquidity minimum-liquidity))

      ;; Mark pool as initialized
      (var-set pool-initialized true)

      (ok initial-liquidity)
    )
  )
)

;; Add liquidity to the pool
(define-public (add-liquidity (btc-nft-amount uint) (stx-amount uint) (min-liquidity uint))
  (let (
    (current-btc (var-get reserve-btc-nft))
    (current-stx (var-get reserve-stx))
    (total-liq (var-get total-liquidity-tokens))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> btc-nft-amount u0) err-zero-amount)
    (asserts! (> stx-amount u0) err-zero-amount)

    ;; Calculate liquidity tokens to mint
    (let (
      (liq-from-btc (/ (* btc-nft-amount total-liq) current-btc))
      (liq-from-stx (/ (* stx-amount total-liq) current-stx))
      (liquidity-minted (if (<= liq-from-btc liq-from-stx) liq-from-btc liq-from-stx))
    )
      (asserts! (>= liquidity-minted min-liquidity) err-slippage-too-high)

      ;; Update reserves
      (var-set reserve-btc-nft (+ current-btc btc-nft-amount))
      (var-set reserve-stx (+ current-stx stx-amount))

      ;; Update liquidity tokens
      (var-set total-liquidity-tokens (+ total-liq liquidity-minted))
      (map-set liquidity-providers tx-sender
        (+ (default-to u0 (map-get? liquidity-providers tx-sender)) liquidity-minted))

      ;; Record interaction
      (map-set user-last-interaction tx-sender stacks-block-height)

      (ok liquidity-minted)
    )
  )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (liquidity-amount uint) (min-btc uint) (min-stx uint))
  (let (
    (user-liquidity (default-to u0 (map-get? liquidity-providers tx-sender)))
    (total-liq (var-get total-liquidity-tokens))
    (current-btc (var-get reserve-btc-nft))
    (current-stx (var-get reserve-stx))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> liquidity-amount u0) err-zero-amount)
    (asserts! (>= user-liquidity liquidity-amount) err-insufficient-balance)

    ;; Calculate amounts to return
    (let (
      (btc-amount (/ (* liquidity-amount current-btc) total-liq))
      (stx-amount (/ (* liquidity-amount current-stx) total-liq))
    )
      (asserts! (>= btc-amount min-btc) err-slippage-too-high)
      (asserts! (>= stx-amount min-stx) err-slippage-too-high)

      ;; Update reserves
      (var-set reserve-btc-nft (- current-btc btc-amount))
      (var-set reserve-stx (- current-stx stx-amount))

      ;; Update liquidity tokens
      (var-set total-liquidity-tokens (- total-liq liquidity-amount))
      (map-set liquidity-providers tx-sender (- user-liquidity liquidity-amount))

      ;; Record interaction
      (map-set user-last-interaction tx-sender stacks-block-height)

      (ok {btc-amount: btc-amount, stx-amount: stx-amount})
    )
  )
)

;; Swap STX for BTC NFT tokens
(define-public (swap-stx-for-btc (stx-in uint) (min-btc-out uint))
  (let (
    (current-btc (var-get reserve-btc-nft))
    (current-stx (var-get reserve-stx))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> stx-in u0) err-zero-amount)

    ;; Calculate output amount with fee (0.3%)
    (let (
      (stx-in-with-fee (- stx-in (/ (* stx-in fee-basis-points) basis-points-scale)))
      (btc-out (/ (* stx-in-with-fee current-btc) (+ current-stx stx-in-with-fee)))
    )
      (asserts! (> btc-out u0) err-invalid-amount)
      (asserts! (>= btc-out min-btc-out) err-slippage-too-high)
      (asserts! (< btc-out current-btc) err-insufficient-liquidity)

      ;; Update reserves (constant product formula: x * y = k)
      (var-set reserve-btc-nft (- current-btc btc-out))
      (var-set reserve-stx (+ current-stx stx-in))

      ;; Record interaction
      (map-set user-last-interaction tx-sender stacks-block-height)

      (ok btc-out)
    )
  )
)

;; Swap BTC NFT tokens for STX
(define-public (swap-btc-for-stx (btc-in uint) (min-stx-out uint))
  (let (
    (current-btc (var-get reserve-btc-nft))
    (current-stx (var-get reserve-stx))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> btc-in u0) err-zero-amount)

    ;; Calculate output amount with fee (0.3%)
    (let (
      (btc-in-with-fee (- btc-in (/ (* btc-in fee-basis-points) basis-points-scale)))
      (stx-out (/ (* btc-in-with-fee current-stx) (+ current-btc btc-in-with-fee)))
    )
      (asserts! (> stx-out u0) err-invalid-amount)
      (asserts! (>= stx-out min-stx-out) err-slippage-too-high)
      (asserts! (< stx-out current-stx) err-insufficient-liquidity)

      ;; Update reserves (constant product formula: x * y = k)
      (var-set reserve-stx (- current-stx stx-out))
      (var-set reserve-btc-nft (+ current-btc btc-in))

      ;; Record interaction
      (map-set user-last-interaction tx-sender stacks-block-height)

      (ok stx-out)
    )
  )
)

;; read only functions
;;

;; Get current reserves
(define-read-only (get-reserves)
  (ok {
    btc-nft: (var-get reserve-btc-nft),
    stx: (var-get reserve-stx)
  })
)

;; Get pool status
(define-read-only (get-pool-status)
  (ok {
    initialized: (var-get pool-initialized),
    total-liquidity: (var-get total-liquidity-tokens),
    reserve-btc: (var-get reserve-btc-nft),
    reserve-stx: (var-get reserve-stx)
  })
)

;; Get user liquidity balance
(define-read-only (get-liquidity-balance (user principal))
  (ok (default-to u0 (map-get? liquidity-providers user)))
)

;; Calculate output amount for a given input (with fee)
(define-read-only (get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint))
  (if (or (is-eq amount-in u0) (is-eq reserve-in u0) (is-eq reserve-out u0))
    (ok u0)
    (let (
      (amount-in-with-fee (- amount-in (/ (* amount-in fee-basis-points) basis-points-scale)))
      (numerator (* amount-in-with-fee reserve-out))
      (denominator (+ reserve-in amount-in-with-fee))
    )
      (ok (/ numerator denominator))
    )
  )
)

;; Calculate input amount needed for a desired output (with fee)
(define-read-only (get-amount-in (amount-out uint) (reserve-in uint) (reserve-out uint))
  (if (or (is-eq amount-out u0) (is-eq reserve-in u0) (is-eq reserve-out u0))
    (ok u0)
    (let (
      (numerator (* reserve-in amount-out))
      (denominator (- reserve-out amount-out))
      (amount-in (+ (/ numerator denominator) u1))
    )
      ;; Adjust for fee
      (ok (/ (* amount-in basis-points-scale) (- basis-points-scale fee-basis-points)))
    )
  )
)

;; Get quote for swapping STX to BTC
(define-read-only (quote-stx-for-btc (stx-amount uint))
  (get-amount-out stx-amount (var-get reserve-stx) (var-get reserve-btc-nft))
)

;; Get quote for swapping BTC to STX
(define-read-only (quote-btc-for-stx (btc-amount uint))
  (get-amount-out btc-amount (var-get reserve-btc-nft) (var-get reserve-stx))
)

;; Get current price ratio (STX per BTC NFT token)
(define-read-only (get-price-ratio)
  (let (
    (btc-reserve (var-get reserve-btc-nft))
    (stx-reserve (var-get reserve-stx))
  )
    (if (is-eq btc-reserve u0)
      (ok u0)
      (ok (/ stx-reserve btc-reserve))
    )
  )
)

;; Get user's share of pool (in basis points)
(define-read-only (get-user-pool-share (user principal))
  (let (
    (user-liq (default-to u0 (map-get? liquidity-providers user)))
    (total-liq (var-get total-liquidity-tokens))
  )
    (if (is-eq total-liq u0)
      (ok u0)
      (ok (/ (* user-liq basis-points-scale) total-liq))
    )
  )
)

;; Check if pool is initialized
(define-read-only (is-pool-initialized)
  (ok (var-get pool-initialized))
)

;; private functions
;;

;; Simple integer square root approximation using fold (non-recursive)
;; Uses Newton's method with fixed iterations
(define-private (sqrt-custom (n uint))
  (if (<= n u1)
    n
    (get result (fold sqrt-custom-fold
      (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16)
      {n: n, result: (/ n u2)}))
  )
)

;; Fold helper for square root iteration
(define-private (sqrt-custom-fold (i uint) (acc {n: uint, result: uint}))
  (let (
    (n (get n acc))
    (x (get result acc))
    (new-x (/ (+ x (/ n x)) u2))
  )
    {n: n, result: (if (< new-x x) new-x x)}
  )
)
