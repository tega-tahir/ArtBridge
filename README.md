# ArtBridge

An automated market maker (AMM) pool for trading tokenized Bitcoin NFTs against Stacks digital assets, facilitating cross-chain asset derivatives trading on the Stacks blockchain.

## Overview

ArtBridge implements a decentralized exchange using the constant product formula (x * y = k) to enable seamless trading between tokenized Bitcoin NFTs and STX tokens. The protocol provides automated liquidity provisioning with fair pricing mechanisms and protects users with slippage controls.

## Features

- **Automated Market Maker**: Implements constant product formula for decentralized price discovery
- **Liquidity Provision**: Users can add/remove liquidity and earn trading fees
- **Cross-Chain Bridge**: Facilitates trading of tokenized Bitcoin NFTs against Stacks assets
- **Fee Structure**: 0.3% trading fee (30 basis points) distributed to liquidity providers
- **Slippage Protection**: Configurable minimum output amounts to protect against price impact
- **Minimum Liquidity Lock**: Initial liquidity includes permanently locked tokens to prevent manipulation
- **Read-Only Price Quotes**: Real-time price calculations without gas costs

## Technical Specifications

### Blockchain Details
- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Contract Parameters
- **Trading Fee**: 0.3% (30 basis points)
- **Minimum Liquidity**: 1,000 units (permanently locked)
- **Price Formula**: Constant product (x * y = k)

### Error Codes
| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-authorized | Unauthorized access attempt |
| u102 | err-insufficient-balance | Insufficient token balance |
| u103 | err-invalid-amount | Invalid amount specified |
| u104 | err-slippage-too-high | Output below minimum acceptable |
| u105 | err-insufficient-liquidity | Pool lacks sufficient reserves |
| u106 | err-pool-not-initialized | Pool not yet initialized |
| u107 | err-pool-already-initialized | Pool already initialized |
| u108 | err-zero-amount | Amount cannot be zero |
| u109 | err-invalid-pair | Invalid trading pair |

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)

### Setup Instructions

1. Clone the repository:
```bash
git clone <repository-url>
cd ArtBridge
```

2. Navigate to the contract directory:
```bash
cd ArtBridge_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Initialize the Pool

Only the contract owner can initialize the pool with initial reserves:

```clarity
(contract-call? .ArtBridge initialize-pool u1000000 u5000000)
;; Initializes pool with 1,000,000 BTC NFT tokens and 5,000,000 STX
;; Returns: (ok initial-liquidity-tokens)
```

### Add Liquidity

Provide liquidity to earn trading fees:

```clarity
(contract-call? .ArtBridge add-liquidity u100000 u500000 u90000)
;; Add 100,000 BTC NFT and 500,000 STX
;; Minimum 90,000 liquidity tokens expected (slippage protection)
;; Returns: (ok liquidity-tokens-minted)
```

### Remove Liquidity

Withdraw your share of the pool:

```clarity
(contract-call? .ArtBridge remove-liquidity u50000 u45000 u220000)
;; Burn 50,000 liquidity tokens
;; Expect minimum 45,000 BTC NFT and 220,000 STX back
;; Returns: (ok {btc-amount: uint, stx-amount: uint})
```

### Swap STX for BTC NFT Tokens

Trade STX for tokenized Bitcoin NFTs:

```clarity
(contract-call? .ArtBridge swap-stx-for-btc u100000 u18000)
;; Swap 100,000 STX for BTC NFT tokens
;; Minimum 18,000 BTC NFT tokens expected
;; Returns: (ok btc-amount-received)
```

### Swap BTC NFT Tokens for STX

Trade tokenized Bitcoin NFTs for STX:

```clarity
(contract-call? .ArtBridge swap-btc-for-stx u10000 u48000)
;; Swap 10,000 BTC NFT tokens for STX
;; Minimum 48,000 STX expected
;; Returns: (ok stx-amount-received)
```

### Query Price Quotes

Get swap quotes without executing transactions:

```clarity
;; Quote for swapping STX to BTC NFT
(contract-call? .ArtBridge quote-stx-for-btc u100000)
;; Returns: (ok btc-amount-out)

;; Quote for swapping BTC NFT to STX
(contract-call? .ArtBridge quote-btc-for-stx u10000)
;; Returns: (ok stx-amount-out)

;; Get current price ratio
(contract-call? .ArtBridge get-price-ratio)
;; Returns: (ok stx-per-btc-ratio)
```

### Check Pool Status

Retrieve current pool information:

```clarity
;; Get reserve balances
(contract-call? .ArtBridge get-reserves)
;; Returns: (ok {btc-nft: uint, stx: uint})

;; Get complete pool status
(contract-call? .ArtBridge get-pool-status)
;; Returns: (ok {initialized: bool, total-liquidity: uint, reserve-btc: uint, reserve-stx: uint})

;; Check your liquidity balance
(contract-call? .ArtBridge get-liquidity-balance tx-sender)
;; Returns: (ok liquidity-tokens)

;; Get your pool share (in basis points)
(contract-call? .ArtBridge get-user-pool-share tx-sender)
;; Returns: (ok share-in-basis-points)
```

## Contract Functions Documentation

### Public Functions

#### `initialize-pool`
```clarity
(define-public (initialize-pool (initial-btc-nft uint) (initial-stx uint)) (response uint uint))
```
Initializes the liquidity pool with initial reserves. Can only be called once by the contract owner.
- **Parameters**:
  - `initial-btc-nft`: Initial BTC NFT token amount
  - `initial-stx`: Initial STX amount
- **Returns**: Initial liquidity tokens minted
- **Access**: Contract owner only

#### `add-liquidity`
```clarity
(define-public (add-liquidity (btc-nft-amount uint) (stx-amount uint) (min-liquidity uint)) (response uint uint))
```
Adds liquidity to the pool and mints liquidity tokens proportional to contribution.
- **Parameters**:
  - `btc-nft-amount`: Amount of BTC NFT tokens to add
  - `stx-amount`: Amount of STX to add
  - `min-liquidity`: Minimum liquidity tokens to receive (slippage protection)
- **Returns**: Liquidity tokens minted

#### `remove-liquidity`
```clarity
(define-public (remove-liquidity (liquidity-amount uint) (min-btc uint) (min-stx uint)) (response {btc-amount: uint, stx-amount: uint} uint))
```
Removes liquidity from the pool by burning liquidity tokens.
- **Parameters**:
  - `liquidity-amount`: Amount of liquidity tokens to burn
  - `min-btc`: Minimum BTC NFT tokens to receive
  - `min-stx`: Minimum STX to receive
- **Returns**: Tuple containing amounts of BTC NFT and STX withdrawn

#### `swap-stx-for-btc`
```clarity
(define-public (swap-stx-for-btc (stx-in uint) (min-btc-out uint)) (response uint uint))
```
Swaps STX for BTC NFT tokens using the AMM formula.
- **Parameters**:
  - `stx-in`: Amount of STX to swap
  - `min-btc-out`: Minimum BTC NFT tokens to receive
- **Returns**: Amount of BTC NFT tokens received

#### `swap-btc-for-stx`
```clarity
(define-public (swap-btc-for-stx (btc-in uint) (min-stx-out uint)) (response uint uint))
```
Swaps BTC NFT tokens for STX using the AMM formula.
- **Parameters**:
  - `btc-in`: Amount of BTC NFT tokens to swap
  - `min-stx-out`: Minimum STX to receive
- **Returns**: Amount of STX received

### Read-Only Functions

#### `get-reserves`
Returns current pool reserves for both assets.

#### `get-pool-status`
Returns comprehensive pool status including initialization state, total liquidity, and reserves.

#### `get-liquidity-balance`
Returns liquidity token balance for a specific user.

#### `get-amount-out`
Calculates output amount for a given input amount (includes fee calculation).

#### `get-amount-in`
Calculates required input amount for a desired output amount (includes fee calculation).

#### `quote-stx-for-btc`
Returns expected BTC NFT tokens for a given STX amount.

#### `quote-btc-for-stx`
Returns expected STX for a given BTC NFT token amount.

#### `get-price-ratio`
Returns current price ratio (STX per BTC NFT token).

#### `get-user-pool-share`
Returns user's share of the pool in basis points.

#### `is-pool-initialized`
Checks if the pool has been initialized.

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Initialize the pool:
```clarity
(contract-call? .ArtBridge initialize-pool u1000000 u5000000)
```

3. Test swaps and liquidity operations using the console.

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p <deployment-plan>
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Thoroughly audit the contract code and test on testnet

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p <deployment-plan>
```

4. Initialize pool with production reserves:
```clarity
(contract-call? .ArtBridge initialize-pool <initial-btc> <initial-stx>)
```

## Security Considerations

### Auditing
- This contract has not been formally audited. Use at your own risk.
- Consider engaging a professional security auditor before mainnet deployment.
- Test thoroughly on devnet and testnet before production use.

### Known Considerations

1. **Minimum Liquidity Lock**: The first liquidity provider's initial liquidity includes 1,000 permanently locked tokens to prevent price manipulation and ensure pool stability.

2. **Slippage Protection**: Always set appropriate `min-output` parameters when swapping or removing liquidity to protect against price movements.

3. **Price Impact**: Large trades relative to pool size will experience significant price impact due to the constant product formula.

4. **Front-Running**: As with all AMMs, trades are susceptible to front-running. Use slippage protection parameters appropriately.

5. **Owner Privileges**: The contract owner can initialize the pool. After initialization, the pool operates autonomously without owner intervention.

6. **Integer Arithmetic**: Clarity uses integer arithmetic. Be aware of rounding in division operations.

7. **Reentrancy**: Clarity's design prevents reentrancy attacks through its trait system and execution model.

### Best Practices

- Always check pool status before executing trades
- Use read-only functions to preview trade outcomes
- Set reasonable slippage tolerances based on market conditions
- Monitor pool reserves and your liquidity positions regularly
- Understand impermanent loss when providing liquidity

## Architecture

### AMM Formula

ArtBridge uses the constant product formula:

```
x * y = k
```

Where:
- `x` = BTC NFT token reserve
- `y` = STX reserve
- `k` = constant product (maintained after each trade)

### Fee Distribution

- Trading fee: 0.3% (30 basis points)
- Fees are automatically added to pool reserves
- Liquidity providers earn fees proportional to their pool share

### Liquidity Token Calculation

Initial liquidity:
```
liquidity = sqrt(btc-amount * stx-amount)
```

Additional liquidity:
```
liquidity = min(
  (btc-amount * total-liquidity) / btc-reserve,
  (stx-amount * total-liquidity) / stx-reserve
)
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

Specify your license here (e.g., MIT, Apache 2.0, GPL-3.0)

## Support

For questions, issues, or feature requests:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation: https://docs.stacks.co/clarity

## Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [AMM Design Patterns](https://uniswap.org/whitepaper.pdf)

## Disclaimer

This software is provided "as is" without warranty of any kind. Trading cryptocurrencies and digital assets involves substantial risk. Users should conduct their own research and consult with financial advisors before engaging with this protocol.