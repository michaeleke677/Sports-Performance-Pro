# Athletic Performance & Achievement Tracker Smart Contract

A comprehensive blockchain-based system for managing athlete profiles, recording verified performance metrics, maintaining competitive leaderboards, and issuing achievement-based digital rewards with role-based access control.

## Overview

This Clarity smart contract provides a complete infrastructure for tracking athletic performance on the Stacks blockchain. It enables the creation of athlete profiles, submission and verification of performance records, competitive leaderboards, and an achievement system with role-based permissions.

## Features

### Core Functionality

- **Athlete Registration**: Create and manage athlete profiles with sport categories and personal information
- **Performance Tracking**: Record and verify athletic performance metrics with units and timestamps
- **Role-Based Access Control**: Separate permissions for athletes, coaches, and administrators
- **Competitive Leaderboards**: Automatically ranked performance boards organized by sport and event
- **Achievement System**: Award badges based on performance milestones and activity
- **Profile Management**: Activate and deactivate athlete profiles while preserving historical data

## Data Structures

### Athlete Registry
Stores core athlete information including name, sport category, age, registration block height, and active status.

### Performance Log
Historical records of all performance submissions indexed by athlete address and sequential performance ID. Each entry includes event description, measured value, unit, recording block, and verification status.

### Leaderboard Registry
Competitive rankings organized by sport category, event name, and rank position. Tracks athlete performance values with submission timestamps.

### Achievement System
Blueprint registry defining achievement criteria and athlete achievement logs tracking earned badges with verification status.

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks required permissions
- `ERR-ATHLETE-NOT-FOUND (u101)`: Referenced athlete does not exist
- `ERR-ATHLETE-ALREADY-EXISTS (u102)`: Athlete registration already exists
- `ERR-INVALID-PERFORMANCE-VALUE (u103)`: Performance metric outside valid range
- `ERR-INVALID-SPORT-TYPE (u104)`: Sport category validation failed
- `ERR-INVALID-TIME-VALUE (u105)`: Time value outside acceptable range
- `ERR-INVALID-INPUT-PARAMETERS (u106)`: General input validation failure

## Public Functions

### Athlete Management

**register-new-athlete**
```clarity
(register-new-athlete (new-athlete-address principal) 
                      (full-name (string-ascii 50)) 
                      (primary-sport (string-ascii 20)) 
                      (current-age uint))
```
Creates a new athlete profile with validated registration data. Initializes performance tracking counter.

**deactivate-athlete-profile**
```clarity
(deactivate-athlete-profile (target-athlete-address principal))
```
Sets athlete profile to inactive status. Only callable by the athlete themselves or contract administrator.

### Performance Recording

**submit-performance-record**
```clarity
(submit-performance-record (target-athlete-address principal)
                          (event-description (string-ascii 50))
                          (performance-value uint)
                          (value-unit (string-ascii 10)))
```
Records a new performance entry. Callable by the athlete, authorized coaches, or administrator. Automatically updates leaderboards.

**verify-performance-record**
```clarity
(verify-performance-record (target-athlete-address principal) 
                          (target-performance-id uint))
```
Marks a performance record as officially verified. Only callable by coaches or administrator.

### Authorization Management

**authorize-coach**
```clarity
(authorize-coach (new-coach-address principal))
```
Grants coaching authorization to specified principal. Administrator only.

**revoke-coach-authorization**
```clarity
(revoke-coach-authorization (target-coach-address principal))
```
Revokes coaching authorization. Administrator only.

### Achievement System

**initialize-achievement-system**
```clarity
(initialize-achievement-system)
```
Initializes the achievement system with predefined templates. Administrator only. Creates three default achievements:
- First Steps: Record your first performance
- Consistent Performer: Record 10 performances
- Verified Athlete: Get 5 verified performance records

**award-achievement**
```clarity
(award-achievement (recipient-athlete-address principal) 
                  (achievement-id uint) 
                  (triggering-performance-id (optional uint)))
```
Awards achievement badge to athlete. Callable by coaches or administrator. Prevents duplicate awards.

## Read-Only Functions

### Athlete Queries

- `get-athlete-profile-data`: Retrieves complete athlete profile
- `get-athlete-total-performances`: Returns performance count for athlete
- `check-athlete-active-status`: Checks if profile is active
- `get-athlete-achievement-total`: Returns total achievements earned

### Performance Queries

- `get-performance-record`: Fetches specific performance by ID
- `get-most-recent-performance`: Returns athlete's latest performance
- `get-first-performance-record`: Returns athlete's initial submission
- `verify-performance-existence`: Confirms performance record exists
- `check-performance-verification-status`: Checks verification status

### Leaderboard Queries

- `get-leaderboard-entry-by-rank`: Retrieves entry at specific rank
- `get-leaderboard-total-entries`: Returns total entries for sport/event

### Achievement Queries

- `verify-achievement-earned`: Checks if achievement has been earned
- `get-athlete-achievement-details`: Retrieves achievement details
- `get-achievement-blueprint`: Fetches achievement definition

### System Queries

- `get-contract-administrator`: Returns deployer address
- `get-global-performance-total`: Returns total system performances
- `check-coach-authorization-status`: Verifies coach permissions

## Validation Rules

### Input Constraints

- Principal addresses must be valid (not burn address)
- Numeric values: 0 to 999,999,999
- Athlete age: 1 to 150 years
- String lengths: 1-50 characters (names/descriptions)
- Sport categories: 1-20 characters
- Measurement units: 1-10 characters

### Authorization Rules

- Athletes can submit their own performances and deactivate their profiles
- Coaches can submit performances, verify records, and award achievements
- Administrator can perform all operations including coach management

## Usage Examples

### Register an Athlete
```clarity
(contract-call? .athletic-tracker register-new-athlete 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  "John Smith"
  "Track"
  u25)
```

### Submit a Performance
```clarity
(contract-call? .athletic-tracker submit-performance-record
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  "100m Sprint"
  u1050
  "seconds")
```

### Verify a Performance
```clarity
(contract-call? .athletic-tracker verify-performance-record
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u1)
```

### Check Leaderboard
```clarity
(contract-call? .athletic-tracker get-leaderboard-entry-by-rank
  "Track"
  "100m Sprint"
  u1)
```

## Security Considerations

- All inputs are validated before processing
- Role-based access control prevents unauthorized operations
- Duplicate registrations and achievement awards are blocked
- Historical data is preserved when profiles are deactivated
- Performance verification requires authorized personnel

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Storage**: On-chain maps and data variables
- **Consensus**: Proof of Transfer (PoX)

## Limitations

- Performance records are immutable once created
- Leaderboard rankings are position-based (not performance-sorted)
- Achievement system requires manual awarding by authorized personnel
- Maximum string lengths are fixed at deployment time