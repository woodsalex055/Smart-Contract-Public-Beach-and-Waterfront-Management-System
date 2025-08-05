# Smart Contract Public Beach and Waterfront Management System

A comprehensive blockchain-based system for managing public beaches and waterfront areas using Stacks smart contracts written in Clarity.

## System Overview

This system consists of five interconnected smart contracts that handle different aspects of beach and waterfront management:

### 1. Water Quality Monitoring Contract (`water-quality.clar`)
- Tests for bacteria levels, algae blooms, and pollution indicators
- Maintains historical water quality data
- Issues alerts when quality thresholds are exceeded
- Supports multiple testing locations along the waterfront

### 2. Lifeguard Scheduling Contract (`lifeguard-scheduling.clar`)
- Coordinates lifeguard coverage based on weather conditions
- Adjusts schedules based on crowd levels and water conditions
- Tracks lifeguard certifications and availability
- Manages emergency response protocols

### 3. Beach Equipment Rental Contract (`equipment-rental.clar`)
- Manages rental of umbrellas, chairs, and water sports equipment
- Handles reservations and payment processing
- Tracks equipment inventory and maintenance schedules
- Supports seasonal pricing and availability

### 4. Marine Wildlife Protection Contract (`wildlife-protection.clar`)
- Monitors and protects nesting areas for sea turtles and shore birds
- Tracks wildlife sightings and migration patterns
- Manages protected area designations and access restrictions
- Coordinates with conservation organizations

### 5. Coastal Erosion Tracking Contract (`erosion-tracking.clar`)
- Monitors beach erosion measurements and trends
- Coordinates sand replenishment projects
- Tracks coastal infrastructure impact
- Manages environmental impact assessments

## Key Features

- **Decentralized Management**: All beach operations are managed through transparent smart contracts
- **Real-time Monitoring**: Continuous tracking of water quality, wildlife, and erosion data
- **Automated Scheduling**: Smart scheduling based on environmental conditions and demand
- **Equipment Management**: Comprehensive rental and inventory tracking system
- **Conservation Focus**: Built-in wildlife protection and environmental monitoring
- **Native Clarity Syntax**: Uses proper Clarity comparison operators (`<`, `>`, `<=`, `>=`) without HTML encoding

## Contract Architecture

Each contract is designed to be:
- **Independent**: No cross-contract dependencies for maximum reliability
- **Secure**: Proper access controls and data validation
- **Scalable**: Efficient data structures for handling large datasets
- **Transparent**: All operations are publicly auditable on the blockchain
- **Pure Clarity**: Native syntax throughout with proper comparison operators

## Data Types Used

- **uint**: For numerical measurements, counts, and timestamps
- **principal**: For user addresses and authority management
- **string-ascii**: For location names, equipment types, and status messages
- **bool**: For flags and status indicators
- **optional**: For nullable data fields
- **maps**: For efficient key-value storage of records

## Access Control

Each contract implements role-based access control:
- **Contract Owner**: Full administrative access
- **Authorized Personnel**: Beach managers, lifeguards, equipment operators
- **Public Users**: Read access to public data, rental capabilities
- **Emergency Services**: Special access for safety-critical operations

## Getting Started

1. Deploy contracts to Stacks testnet/mainnet
2. Initialize each contract with appropriate authorities
3. Set up monitoring systems to feed data to contracts
4. Configure frontend applications to interact with contracts
5. Train staff on blockchain-based management procedures

## Testing

The system includes comprehensive tests using Vitest:
- Unit tests for each contract function
- Integration tests for multi-contract workflows
- Edge case testing for error conditions
- Performance tests for high-load scenarios

## Deployment

Use Clarinet for local development and testing:
\`\`\`bash
clarinet console
clarinet test
clarinet deploy
\`\`\`

## Contributing

Please follow Clarity best practices:
- Use proper error handling with meaningful error codes
- Implement comprehensive input validation
- Follow consistent naming conventions
- Include detailed comments for complex logic
- Test all edge cases thoroughly

## License

This project is licensed under the MIT License - see the LICENSE file for details.
\`\`\`

\`\`\`clar file="contracts/water-quality.clar"
;; Water Quality Monitoring Contract
;; Manages water quality testing and monitoring for public beaches

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-LOCATION (err u101))
(define-constant ERR-INVALID-READING (err u102))
(define-constant ERR-LOCATION-EXISTS (err u103))
(define-constant ERR-LOCATION-NOT-FOUND (err u104))

;; Data Variables
(define-data-var next-test-id uint u1)
(define-data-var alert-threshold-bacteria uint u200)
(define-data-var alert-threshold-algae uint u50)
(define-data-var alert-threshold-pollution uint u30)

;; Data Maps
(define-map authorized-testers principal bool)
(define-map testing-locations
{ location-id: uint }
{
name: (string-ascii 50),
latitude: uint,
longitude: uint,
active: bool,
last-test-date: uint
}
)

(define-map water-quality-tests
{ test-id: uint }
{
location-id: uint,
tester: principal,
test-date: uint,
bacteria-level: uint,
algae-level: uint,
pollution-level: uint,
ph-level: uint,
temperature: uint,
safe-for-swimming: bool
}
)

(define-map location-alerts
{ location-id: uint }
{
alert-active: bool,
alert-type: (string-ascii 20),
alert-date: uint,
resolved: bool
}
)

;; Authorization Functions
(define-public (add-authorized-tester (tester principal))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(ok (map-set authorized-testers tester true))
)
)

(define-public (remove-authorized-tester (tester principal))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(ok (map-delete authorized-testers tester))
)
)

;; Location Management
(define-public (add-testing-location
(location-id uint)
(name (string-ascii 50))
(latitude uint)
(longitude uint))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(asserts! (is-none (map-get? testing-locations { location-id: location-id })) ERR-LOCATION-EXISTS)
(ok (map-set testing-locations
{ location-id: location-id }
{
name: name,
latitude: latitude,
longitude: longitude,
active: true,
last-test-date: u0
}
))
)
)

(define-public (deactivate-location (location-id uint))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(match (map-get? testing-locations { location-id: location-id })
location-data (ok (map-set testing-locations
{ location-id: location-id }
(merge location-data { active: false })
))
ERR-LOCATION-NOT-FOUND
)
)
)

;; Water Quality Testing
(define-public (submit-water-test
(location-id uint)
(bacteria-level uint)
(algae-level uint)
(pollution-level uint)
(ph-level uint)
(temperature uint))
(let
(
(test-id (var-get next-test-id))
(current-block-height block-height)
(is-safe (and
(< bacteria-level (var-get alert-threshold-bacteria))
(< algae-level (var-get alert-threshold-algae))
(< pollution-level (var-get alert-threshold-pollution))
))
)
(begin
(asserts! (default-to false (map-get? authorized-testers tx-sender)) ERR-NOT-AUTHORIZED)
(asserts! (is-some (map-get? testing-locations { location-id: location-id })) ERR-LOCATION-NOT-FOUND)
(asserts! (and (> bacteria-level u0) (< bacteria-level u1000)) ERR-INVALID-READING)
(asserts! (and (> algae-level u0) (< algae-level u500)) ERR-INVALID-READING)
(asserts! (and (> pollution-level u0) (< pollution-level u100)) ERR-INVALID-READING)

      ;; Record the test
      (map-set water-quality-tests
        { test-id: test-id }
        {
          location-id: location-id,
          tester: tx-sender,
          test-date: current-block-height,
          bacteria-level: bacteria-level,
          algae-level: algae-level,
          pollution-level: pollution-level,
          ph-level: ph-level,
          temperature: temperature,
          safe-for-swimming: is-safe
        }
      )
      
      ;; Update location last test date
      (match (map-get? testing-locations { location-id: location-id })
        location-data (map-set testing-locations 
          { location-id: location-id }
          (merge location-data { last-test-date: current-block-height })
        )
        false
      )
      
      ;; Check for alerts
      (if (not is-safe)
        (begin
          (map-set location-alerts
            { location-id: location-id }
            {
              alert-active: true,
              alert-type: "WATER-QUALITY",
              alert-date: current-block-height,
              resolved: false
            }
          )
          (var-set next-test-id (+ test-id u1))
          (ok { test-id: test-id, alert-issued: true })
        )
        (begin
          (var-set next-test-id (+ test-id u1))
          (ok { test-id: test-id, alert-issued: false })
        )
      )
    )
)
)

;; Alert Management
(define-public (resolve-alert (location-id uint))
(begin
(asserts! (default-to false (map-get? authorized-testers tx-sender)) ERR-NOT-AUTHORIZED)
(match (map-get? location-alerts { location-id: location-id })
alert-data (ok (map-set location-alerts
{ location-id: location-id }
(merge alert-data { resolved: true, alert-active: false })
))
ERR-LOCATION-NOT-FOUND
)
)
)

;; Threshold Management
(define-public (update-bacteria-threshold (new-threshold uint))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(asserts! (and (> new-threshold u0) (< new-threshold u1000)) ERR-INVALID-READING)
(ok (var-set alert-threshold-bacteria new-threshold))
)
)

(define-public (update-algae-threshold (new-threshold uint))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(asserts! (and (> new-threshold u0) (< new-threshold u500)) ERR-INVALID-READING)
(ok (var-set alert-threshold-algae new-threshold))
)
)

(define-public (update-pollution-threshold (new-threshold uint))
(begin
(asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
(asserts! (and (> new-threshold u0) (< new-threshold u100)) ERR-INVALID-READING)
(ok (var-set alert-threshold-pollution new-threshold))
)
)

;; Read-only Functions
(define-read-only (get-location-info (location-id uint))
(map-get? testing-locations { location-id: location-id })
)

(define-read-only (get-test-results (test-id uint))
(map-get? water-quality-tests { test-id: test-id })
)

(define-read-only (get-location-alert (location-id uint))
(map-get? location-alerts { location-id: location-id })
)

(define-read-only (is-authorized-tester (tester principal))
(default-to false (map-get? authorized-testers tester))
)

(define-read-only (get-current-thresholds)
{
bacteria: (var-get alert-threshold-bacteria),
algae: (var-get alert-threshold-algae),
pollution: (var-get alert-threshold-pollution)
}
)

(define-read-only (get-next-test-id)
(var-get next-test-id)
)
