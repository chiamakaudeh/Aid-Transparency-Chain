# Refugee Aid Distribution Platform

## Overview

The Refugee Aid Distribution Platform is a decentralized blockchain-based system built on the Stacks blockchain for transparent management of humanitarian assistance programs targeting displaced populations. The platform enables secure beneficiary enrollment, resource inventory management, transparent donation tracking, and equitable distribution of aid resources using priority-based allocation mechanisms.

## Features

- Secure beneficiary registration and verification system
- Multi-category resource inventory management
- Transparent donation tracking with immutable ledger
- Priority-based resource allocation with family size multipliers
- Role-based access control for staff members
- Comprehensive audit trail for all operations
- Emergency pause functionality for platform maintenance

## Supported Resource Categories

The platform supports five primary categories of humanitarian aid:

1. Food
2. Shelter
3. Medical supplies
4. Education materials
5. Clothing

## Architecture

### Data Structures

**Registered Beneficiaries**
- Stores comprehensive beneficiary profiles including personal information, verification status, priority level, and aid history
- Each beneficiary receives a unique sequential identifier

**Aid Resource Inventory**
- Tracks available and distributed units for each resource category
- Maintains unit cost in microSTX for accounting purposes

**Beneficiary Resource Assignments**
- Links beneficiaries to allocated resources
- Tracks allocation lifecycle from approval to delivery confirmation

**Donor Contribution Ledger**
- Immutable record of all financial contributions
- Includes donor information, amounts, timestamps, and optional messages

**Platform Staff Registry**
- Access control system for authorized personnel
- Maintains role assignments and authorization timestamps

### Key Constants

**Operational Parameters**
- Minimum donation threshold: 1,000,000 microSTX
- Maximum single allocation: 10,000,000 units
- Maximum age limit: 120 years
- Maximum family size: 50 members
- Priority levels: 1 (low) to 5 (critical)

**String Length Limits**
- Name: 1-50 characters
- Location: 1-100 characters
- Staff role: 1-20 characters
- Donor message: Maximum 200 characters

## Core Functions

### Administrator Functions

**authorize-staff-member**
```clarity
(authorize-staff-member (staff-account principal) (staff-role (string-ascii 20)))
```
Grants staff privileges to a principal address. Only callable by the platform administrator.

**setup-resource-category**
```clarity
(setup-resource-category (resource-name (string-ascii 9)) (cost-per-unit uint))
```
Initializes inventory tracking for a new aid resource category.

**toggle-platform-pause**
```clarity
(toggle-platform-pause)
```
Activates or deactivates emergency platform suspension for maintenance or critical situations.

**revoke-staff-authorization**
```clarity
(revoke-staff-authorization (staff-account principal))
```
Removes staff privileges from a principal address.

### Public Functions

**register-beneficiary**
```clarity
(register-beneficiary 
  (name (string-ascii 50))
  (age uint)
  (family-size uint)
  (location (string-ascii 100))
  (priority uint))
```
Registers a new refugee beneficiary with comprehensive profile information. Returns a unique beneficiary ID.

**verify-beneficiary**
```clarity
(verify-beneficiary (beneficiary-id uint))
```
Confirms beneficiary identity and eligibility. Only callable by authorized staff. Required before aid allocation.

**donate-resources**
```clarity
(donate-resources 
  (resource-category (string-ascii 9))
  (quantity uint)
  (message (optional (string-ascii 200))))
```
Processes a financial donation to fund resource procurement. Transfers STX and increases inventory.

**allocate-aid-resources**
```clarity
(allocate-aid-resources 
  (beneficiary-id uint)
  (resource-category (string-ascii 9))
  (base-quantity uint))
```
Allocates resources to a verified beneficiary. Applies priority and family size multipliers. Only callable by authorized staff.

**confirm-delivery**
```clarity
(confirm-delivery 
  (beneficiary-id uint)
  (resource-category (string-ascii 9)))
```
Confirms successful physical delivery of allocated resources. Only callable by authorized staff.

### Read-Only Functions

**get-beneficiary-profile**
```clarity
(get-beneficiary-profile (beneficiary-id uint))
```
Retrieves comprehensive profile information for a registered beneficiary.

**get-inventory-status**
```clarity
(get-inventory-status (resource-category (string-ascii 9)))
```
Returns current inventory status for a specific resource category.

**get-allocation-details**
```clarity
(get-allocation-details (beneficiary-id uint) (resource-category (string-ascii 9)))
```
Retrieves allocation details for a specific beneficiary and resource type.

**get-donation-record**
```clarity
(get-donation-record (donation-id uint))
```
Retrieves complete record of a specific donation transaction.

**get-platform-statistics**
```clarity
(get-platform-statistics)
```
Returns aggregate statistics including total donations, beneficiary count, and distribution count.

**check-staff-status**
```clarity
(check-staff-status (staff-account principal))
```
Checks if a principal address has staff authorization.

**get-supported-categories**
```clarity
(get-supported-categories)
```
Returns the list of supported resource categories.

**get-pause-status**
```clarity
(get-pause-status)
```
Returns current operational status of the platform.

## Allocation Algorithm

The platform uses an intelligent allocation algorithm that adjusts requested quantities based on:

1. **Priority Level**: Beneficiaries with priority level 4 or 5 receive a 2x multiplier
2. **Family Size**: Families with more than 3 members receive a 2x multiplier
3. **Maximum Cap**: Final allocation is capped at the maximum single allocation limit

Final allocation formula:
```
final_allocation = base_quantity × urgency_multiplier × family_multiplier
(capped at maximum_single_allocation)
```

## Error Codes

- `u1001`: Unauthorized access
- `u1002`: Beneficiary not found
- `u1003`: Beneficiary already registered
- `u1004`: Invalid resource type
- `u1005`: Insufficient resources
- `u1006`: Invalid amount
- `u1007`: Donation failed
- `u1008`: Already verified
- `u1009`: Not verified
- `u1010`: Invalid priority level
- `u1011`: Resource limit exceeded
- `u1012`: Invalid input
- `u1013`: Invalid string length
- `u1014`: Invalid age
- `u1015`: Invalid family size

## Security Features

- Role-based access control for sensitive operations
- Administrator-only functions for critical system changes
- Platform pause mechanism for emergency situations
- Comprehensive input validation on all functions
- Principal validation to prevent operations with burn addresses
- Verification requirement before resource allocation

## Workflow

### Typical Aid Distribution Flow

1. **Administrator Setup**
   - Deploy contract
   - Authorize staff members
   - Initialize resource categories

2. **Beneficiary Onboarding**
   - Beneficiary registers with personal information
   - Staff verifies beneficiary identity and eligibility

3. **Resource Funding**
   - Donors contribute STX to fund specific resource categories
   - Donations are recorded in immutable ledger
   - Inventory is updated automatically

4. **Aid Distribution**
   - Staff allocates resources based on verified beneficiary needs
   - System applies priority and family size multipliers
   - Allocation is approved and inventory is decremented

5. **Delivery Confirmation**
   - Staff confirms physical delivery to beneficiary
   - Distribution status is updated to "distributed"
   - Statistics are updated

## Usage Examples

### Registering a Beneficiary
```clarity
(contract-call? .refugee-aid register-beneficiary 
  "John Doe" 
  u35 
  u5 
  "Refugee Camp A" 
  u4)
```

### Making a Donation
```clarity
(contract-call? .refugee-aid donate-resources 
  "food" 
  u100 
  (some "In memory of Jane Smith"))
```

### Allocating Resources
```clarity
(contract-call? .refugee-aid allocate-aid-resources 
  u1 
  "food" 
  u50)
```