# Digital Rights Management Platform Contract

A comprehensive blockchain-based platform enabling content creators to register digital assets, issue customizable licenses, automate royalty distributions, manage collaborative revenue sharing, and resolve disputes through decentralized governance mechanisms.

## Overview

This smart contract provides a complete digital rights management system built on the Stacks blockchain using Clarity. It allows creators to protect their digital content, monetize through flexible licensing models, and manage relationships with licensees through transparent, automated processes.

## Core Features

### Content Registration
- Register digital assets with cryptographic hash verification
- Set base pricing and royalty percentages
- Control content availability status
- Track license issuance and revenue metrics

### License Management
- Three license types: commercial, personal, and educational
- Dynamic pricing based on license category
- Configurable license duration with platform-enforced constraints
- Automated license expiration tracking
- Fast license validity lookup system

### User Accounts
- Profile creation with display names and hashed email addresses
- Verification system for trusted users
- Track registered content count and lifetime earnings
- Reputation scoring system

### Payment Distribution
- Automated royalty splits between platform and creators
- Platform fee calculated in basis points (default 2.5%)
- Direct STX token transfers
- Earnings tracking for all participants

### Revenue Sharing
- Configure collaborative revenue splits with multiple recipients
- Percentage-based allocation system (supports up to 100% in basis points)
- Flexible addition and removal of revenue partners

### Dispute Resolution
- File disputes for copyright infringement, plagiarism, or misuse
- Decentralized moderation system
- Track dispute status from filing to resolution
- Permanent on-chain record of all disputes

### Platform Governance
- Moderator authorization and management
- Configurable platform parameters (fees, duration constraints)
- Admin-controlled user verification
- Role-based access control

## Technical Specifications

### Data Structures

**Digital Content Records**
- Owner principal
- Title (up to 256 ASCII characters)
- Description (up to 1024 UTF-8 characters)
- Cryptographic hash (64 ASCII characters)
- Base price in microSTX
- Creator royalty percentage (in basis points)
- Availability status
- Registration block height
- License count and accumulated revenue

**License Agreements**
- Associated content ID
- License holder principal
- Agreement type (commercial/personal/educational)
- Activation and expiration block heights
- Payment amount
- Active status flag

**User Profiles**
- Display name (up to 64 UTF-8 characters)
- Hashed email address
- Verification status
- Content registration count
- Lifetime earnings total
- Reputation score

**Dispute Cases**
- Disputed content ID
- Filing and accused parties
- Category (copyright/plagiarism/misuse)
- Description (up to 512 UTF-8 characters)
- Resolution status (open/resolved/dismissed)
- Filing and resolution block heights
- Resolving moderator

### Default Parameters

- Platform fee: 250 basis points (2.5%)
- Minimum license duration: 86,400 blocks
- Maximum license duration: 525,600 blocks
- Initial reputation score: 100

### License Pricing Model

- Commercial licenses: 2x base price
- Personal licenses: 1x base price
- Educational licenses: 0.5x base price

## Public Functions

### User Management

**register-user-profile**
```clarity
(register-user-profile (display-name (string-utf8 64)) (email-hash (string-ascii 64)))
```
Creates a new user account profile with display name and hashed email.

**modify-user-profile**
```clarity
(modify-user-profile (display-name (string-utf8 64)) (email-hash (string-ascii 64)))
```
Updates an existing user profile's display name and email hash.

**verify-user-account**
```clarity
(verify-user-account (user-address principal))
```
Marks a user account as verified. Requires platform owner or moderator privileges.

### Content Management

**register-digital-content**
```clarity
(register-digital-content (content-title (string-ascii 256)) (content-description (string-utf8 1024)) (cryptographic-hash (string-ascii 64)) (base-price uint) (royalty-percentage uint))
```
Registers new digital content with metadata and pricing. Returns the new content ID.

**update-content-availability**
```clarity
(update-content-availability (content-id uint) (active-status bool))
```
Enables or disables content availability for licensing. Owner-only operation.

**modify-content-price**
```clarity
(modify-content-price (content-id uint) (updated-price uint))
```
Updates the base price for content licenses. Owner-only operation.

### Licensing

**acquire-content-license**
```clarity
(acquire-content-license (content-id uint) (license-category (string-ascii 32)) (license-duration uint))
```
Purchases a license for content. Automatically handles payment distribution and license activation.

**terminate-license**
```clarity
(terminate-license (license-id uint))
```
Deactivates a license agreement. Can be called by content owner or license holder.

### Revenue Sharing

**configure-revenue-sharing**
```clarity
(configure-revenue-sharing (content-id uint) (recipient principal) (allocation-percentage uint))
```
Sets up revenue sharing with a collaborator. Percentage in basis points (max 10000).

**remove-revenue-allocation**
```clarity
(remove-revenue-allocation (content-id uint) (recipient principal))
```
Removes a revenue sharing configuration for a specific recipient.

### Dispute Management

**submit-dispute-case**
```clarity
(submit-dispute-case (content-id uint) (accused-party principal) (dispute-category (string-ascii 32)) (case-description (string-utf8 512)))
```
Files a new dispute case against another party. Returns the dispute ID.

**resolve-dispute-case**
```clarity
(resolve-dispute-case (dispute-id uint) (resolution-decision (string-ascii 16)))
```
Resolves an open dispute case. Requires platform owner or moderator privileges.

### Platform Administration

**grant-moderator-privileges**
```clarity
(grant-moderator-privileges (moderator-candidate principal))
```
Authorizes a user as a platform moderator. Owner-only operation.

**revoke-moderator-privileges**
```clarity
(revoke-moderator-privileges (moderator-address principal))
```
Removes moderator authorization from a user. Owner-only operation.

**adjust-platform-commission**
```clarity
(adjust-platform-commission (new-fee-rate uint))
```
Updates the platform fee rate in basis points (max 1000 = 10%). Owner-only operation.

**configure-duration-constraints**
```clarity
(configure-duration-constraints (minimum-blocks uint) (maximum-blocks uint))
```
Sets minimum and maximum license duration limits. Owner-only operation.

## Read-Only Functions

- `retrieve-content-details`: Get content metadata by ID
- `retrieve-license-details`: Get license agreement data by ID
- `retrieve-user-account`: Get user profile information
- `retrieve-dispute-details`: Get dispute case information
- `retrieve-revenue-allocation`: Get revenue sharing configuration
- `verify-active-license`: Check if a user has an active license for content
- `retrieve-platform-fee-rate`: Get current platform fee in basis points
- `compute-license-cost`: Calculate license cost based on type
- `retrieve-administrator-address`: Get platform owner address

## Error Codes

### Access Control
- ERR-OWNER-ONLY (100): Operation requires platform owner privileges
- ERR-NOT-FOUND (101): Requested resource does not exist
- ERR-UNAUTHORIZED-ACCESS (102): Caller lacks permission for this operation
- ERR-ALREADY-EXISTS (103): Resource already exists

### Validation
- ERR-INVALID-AMOUNT (104): Invalid payment or price amount
- ERR-INSUFFICIENT-BALANCE (105): Insufficient STX balance
- ERR-INVALID-LICENSE-TYPE (106): Unsupported license category
- ERR-CONTENT-NOT-ACTIVE (107): Content is not available for licensing
- ERR-LICENSE-EXPIRED (108): License has expired
- ERR-INVALID-DISPUTE-STATUS (109): Invalid dispute status or category
- ERR-INVALID-PERCENTAGE (110): Percentage value exceeds maximum
- ERR-INVALID-DURATION (111): License duration outside allowed range
- ERR-TRANSFER-FAILED (112): STX transfer failed
- ERR-INVALID-INPUT (113): Invalid input parameter

## Usage Examples

### Registering Content
```clarity
(contract-call? .drm-platform register-digital-content 
  "My Digital Artwork" 
  u"A beautiful digital painting" 
  "abc123hash..." 
  u1000000 
  u1000)
```

### Acquiring a License
```clarity
(contract-call? .drm-platform acquire-content-license 
  u1 
  "personal" 
  u144000)
```

### Setting Up Revenue Sharing
```clarity
(contract-call? .drm-platform configure-revenue-sharing 
  u1 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  u2500)
```