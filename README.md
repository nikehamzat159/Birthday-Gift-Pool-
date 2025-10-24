# Birthday Gift Pool Smart Contract

A Clarity smart contract that enables collaborative birthday gift giving on the Stacks blockchain. Users can create gift pools for recipients, accept contributions from multiple people, and allow recipients to claim their accumulated gifts on their birthday.

## Overview

This contract facilitates decentralized birthday gift pooling, eliminating the need for trusted intermediaries when collecting money for group gifts.

## Features

### Core Functionality
- **Create Gift Pools**: Set up pools with recipient address, birthday (block height), and optional target amount
- **Contribute to Pools**: Anyone can contribute STX to active gift pools
- **Claim Gifts**: Recipients can claim their accumulated gifts on or after their birthday
- **Pool Management**: Creators can open/close pools and manage contributions
- **Refund Mechanism**: Contributors can withdraw from closed, unclaimed pools
- **Emergency Controls**: Contract owner can intervene in critical situations

### Data Tracking
- Track all pools with unique IDs
- Monitor individual contributions per user per pool
- View user's recipient pools and contribution history
- Query pool status, amounts, and metadata

## Public Functions

### `create-pool`
```clarity
(create-pool (recipient principal) (birthday uint) (target-amount uint))
```
Creates a new gift pool. Returns the pool ID.
- `recipient`: Address that will receive the gift
- `birthday`: Block height representing the birthday
- `target-amount`: Fundraising goal in microSTX

### `contribute`
```clarity
(contribute (pool-id uint) (amount uint))
```
Contribute STX to an active pool. Multiple contributions from same user accumulate.

### `claim-gift`
```clarity
(claim-gift (pool-id uint))
```
Allows recipient to claim their gift on/after birthday. Transfers all contributed STX to recipient and marks pool as claimed.

### `close-pool`
```clarity
(close-pool (pool-id uint))
```
Pool creator can deactivate the pool, preventing further contributions.

### `refund-contribution`
```clarity
(refund-contribution (pool-id uint))
```
Contributors can withdraw their funds from closed, unclaimed pools.

### `update-pool-status`
```clarity
(update-pool-status (pool-id uint) (active bool))
```
Pool creator can toggle pool active status.

### `emergency-withdraw`
```clarity
(emergency-withdraw (pool-id uint))
```
Contract owner only. Withdraws pool funds in emergency situations.

## Read-Only Functions

### `get-pool`
```clarity
(get-pool (pool-id uint))
```
Returns complete pool information including recipient, amounts, status, etc.

### `get-contribution`
```clarity
(get-contribution (pool-id uint) (contributor principal))
```
Returns contribution details for a specific user in a pool.

### `get-user-pools`
```clarity
(get-user-pools (user principal))
```
Lists all pool IDs where the user is the recipient.

### `get-contributor-pools`
```clarity
(get-contributor-pools (contributor principal))
```
Lists all pool IDs where the user has contributed.

### `get-pool-nonce`
```clarity
(get-pool-nonce)
```
Returns the current pool counter (total pools created).

### `is-birthday-today`
```clarity
(is-birthday-today (birthday uint))
```
Checks if a given birthday block height matches current time.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation requires contract owner |
| u101 | err-not-found | Pool or contribution not found |
| u102 | err-unauthorized | User not authorized for action |
| u103 | err-already-exists | Resource already exists |
| u104 | err-invalid-amount | Amount must be greater than zero |
| u105 | err-pool-closed | Pool is not active |
| u106 | err-pool-active | Pool must be closed for this action |
| u107 | err-no-contributions | Pool has no contributions |
| u108 | err-already-claimed | Gift has already been claimed |
| u109 | err-not-birthday | Birthday has not arrived yet |

## Usage Example

```clarity
;; 1. Create a pool for Alice's birthday (block 1000000) with 5000 STX goal
(contract-call? .birthday-gift-pool create-pool 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u1000000
  u5000000000)
;; Returns: (ok u1)

;; 2. Bob contributes 1000 STX to pool #1
(contract-call? .birthday-gift-pool contribute u1 u1000000000)

;; 3. Carol contributes 2000 STX to pool #1
(contract-call? .birthday-gift-pool contribute u1 u2000000000)

;; 4. On/after block 1000000, Alice claims her gift
(contract-call? .birthday-gift-pool claim-gift u1)
;; Returns: (ok u3000000000) - transfers 3000 STX to Alice
```

## Security Considerations

- **Authorization**: Only pool creators can manage their pools; only recipients can claim
- **Fund Safety**: STX held by contract using `as-contract` wrapper
- **Double-Claim Prevention**: Pools marked as claimed to prevent re-claiming
- **Birthday Validation**: Claims only allowed on/after birthday block height
- **Refund Protection**: Refunds only available for closed, unclaimed pools

## Technical Details

- **Language**: Clarity (Stacks blockchain)
- **Contract Size**: ~193 lines
- **Storage**: Maps for pools, contributions, and user indexes
- **Max Pools per User**: 100 (adjustable via `as-max-len?`)
- **Amount Unit**: microSTX (1 STX = 1,000,000 microSTX)

