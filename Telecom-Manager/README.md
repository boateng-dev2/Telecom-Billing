# Wireless Telecommunications Billing Platform

A decentralized billing and subscription management platform for wireless service providers built on the Stacks blockchain using Clarity smart contracts.

## Overview

This smart contract enables transparent pricing, automated billing cycles, usage tracking, payment processing, and customer dispute resolution with on-chain verification and accountability. It provides a trustless infrastructure for telecommunications service providers to manage their customers, plans, and billing operations.

## Key Features

- **Provider Registration**: Service providers can register and manage their business profiles on-chain
- **Service Plan Management**: Create and manage multiple wireless service plans with customizable pricing
- **Subscription Management**: Handle customer subscriptions with automatic renewal capabilities
- **Usage Tracking**: Monitor data, voice, and text message consumption in real-time
- **Automated Billing**: Generate billing statements based on subscription fees and overage charges
- **Payment Processing**: Process customer payments with on-chain transaction records
- **Dispute Resolution**: Built-in dispute filing and resolution system with time-bound windows
- **Transparency**: All transactions and billing information stored on-chain for verification

## Contract Constants

### Operational Parameters

- **minimum-subscription-price**: 100 (smallest allowed subscription fee)
- **maximum-subscription-price**: 100,000,000 (largest allowed subscription fee)
- **dispute-resolution-window**: 144 blocks (time window to file disputes)
- **maximum-overage-rate-multiplier**: 5x (maximum overage rate multiplier)
- **billing-cycle-duration**: 4,320 blocks (standard billing cycle length)

### Usage Limits

- **maximum-data-megabytes**: 1,000,000,000 MB
- **maximum-voice-minutes**: 10,000,000 minutes
- **maximum-text-messages**: 10,000,000 messages
- **maximum-plan-identifier**: 1,000,000 unique plans

## Data Structures

### Service Plans

Stores wireless service plan information including:
- Plan name and description
- Monthly subscription fee
- Included data, voice minutes, and text messages
- Excess usage rates for each resource type
- Plan availability status and creation timestamp

### Customer Subscriptions

Tracks active customer subscriptions with:
- Active plan identifier
- Subscription start and end timestamps
- Recurring payment amount
- Auto-renewal settings
- Current subscription status
- Payment grace period information

### Billing Cycle Usage

Records usage metrics for each billing cycle:
- Data consumed (in megabytes)
- Voice minutes used
- Text messages sent
- Last updated timestamp

### Billing Statements

Generated invoices containing:
- Subscription base charges
- Overage usage charges
- Total invoice amount
- Payment status and due date
- Payment received timestamp

### Payment Records

Transaction history including:
- Paying customer and receiving provider
- Transaction amount and category
- Blockchain transaction hash
- Completion status

### Billing Disputes

Dispute tracking with:
- Disputing customer and target provider
- Disputed billing cycle and amount
- Dispute explanation
- Resolution status and outcome details

### Service Providers

Provider registry containing:
- Business name and description
- Operational status
- Trust rating
- Active subscriber count
- Support contact information

## Public Functions

### Provider Operations

#### register-service-provider
```clarity
(register-service-provider (business-name (string-ascii 64))
                          (business-description (string-ascii 256))
                          (support-contact (string-ascii 128)))
```
Registers a new wireless service provider in the system.

#### create-wireless-service-plan
```clarity
(create-wireless-service-plan (plan-identifier uint)
                             (plan-name (string-ascii 64))
                             (plan-description (string-ascii 256))
                             (monthly-fee uint)
                             (included-data uint)
                             (included-voice uint)
                             (included-sms uint)
                             (excess-data-rate uint)
                             (excess-voice-rate uint)
                             (excess-sms-rate uint))
```
Creates a new service plan with specified pricing and resource allocations.

#### update-plan-availability
```clarity
(update-plan-availability (plan-identifier uint) (availability bool))
```
Toggles plan availability for new subscriptions.

### Customer Operations

#### subscribe-to-plan
```clarity
(subscribe-to-plan (service-provider principal) (plan-identifier uint))
```
Subscribes a customer to a specific service plan.

#### cancel-subscription
```clarity
(cancel-subscription (service-provider principal))
```
Cancels an active subscription.

#### update-auto-renewal
```clarity
(update-auto-renewal (service-provider principal) (auto-renew bool))
```
Enables or disables automatic subscription renewal.

### Usage Tracking

#### record-usage
```clarity
(record-usage (subscriber principal)
              (data-megabytes uint)
              (voice-minutes uint)
              (sms-count uint))
```
Records customer usage for data, voice, and text messages. Only callable by service providers.

### Billing Operations

#### generate-billing-statement
```clarity
(generate-billing-statement (subscriber principal))
```
Generates a billing statement for a customer based on their plan and usage.

#### process-payment
```clarity
(process-payment (service-provider principal) (payment-amount uint))
```
Processes a customer payment for an outstanding bill.

### Dispute Management

#### file-billing-dispute
```clarity
(file-billing-dispute (service-provider principal)
                      (disputed-cycle uint)
                      (disputed-amount uint)
                      (explanation (string-ascii 256)))
```
Files a billing dispute within the resolution window.

#### resolve-dispute
```clarity
(resolve-dispute (dispute-id uint)
                (resolution-status (string-ascii 16))
                (resolution-details (string-ascii 256))
                (refund-amount uint))
```
Resolves a customer dispute with optional refund processing.

## Read-Only Functions

- **get-service-plan**: Retrieve plan details
- **get-subscription-details**: Get customer subscription information
- **get-usage-data**: Query usage statistics for a billing cycle
- **get-billing-statement**: Retrieve billing statement details
- **get-payment-record**: Get payment transaction details
- **get-dispute-details**: View dispute information
- **get-provider-info**: Get service provider details

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required authorization |
| 101 | ERR-RESOURCE-NOT-FOUND | Requested resource does not exist |
| 102 | ERR-PERMISSION-DENIED | Operation not permitted for caller |
| 103 | ERR-INVALID-AMOUNT | Payment amount is invalid |
| 104 | ERR-INSUFFICIENT-FUNDS | Insufficient funds for operation |
| 105 | ERR-SUBSCRIPTION-INACTIVE | Subscription is not active |
| 106 | ERR-RESOURCE-ALREADY-EXISTS | Resource already exists |
| 107 | ERR-INVALID-PARAMETERS | Invalid function parameters |
| 108 | ERR-PAYMENT-PROCESSING-FAILED | Payment processing error |
| 109 | ERR-DISPUTE-DEADLINE-EXCEEDED | Dispute filed too late |
| 110 | ERR-SERVICE-UNAVAILABLE | Service temporarily unavailable |
| 111 | ERR-USAGE-LIMIT-EXCEEDED | Usage exceeds maximum limits |
| 112 | ERR-REFUND-PROCESSING-FAILED | Refund processing error |
| 113 | ERR-VALIDATION-FAILED | Validation checks failed |