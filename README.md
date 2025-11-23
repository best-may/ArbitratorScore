# ArbitratorScore

Arbitrator reputation oracle tracking dispute resolution impartiality, precedent consistency, and party satisfaction across blockchain arbitration cases.

## Overview

ArbitratorScore is a decentralized reputation system built on the Stacks blockchain for tracking and evaluating arbitrator performance in dispute resolution cases. The smart contract provides a transparent, immutable record of arbitrator activities and enables parties involved in disputes to rate arbitrators based on three key metrics: impartiality, precedent consistency, and overall satisfaction.

## Features

- **Arbitrator Registration**: Arbitrators can register on the platform and maintain an active status
- **Case Management**: Create and track arbitration cases with complete metadata
- **Multi-Dimensional Scoring**: Evaluate arbitrators across three key dimensions:
  - Impartiality Score (0-100)
  - Precedent Consistency Score (0-100)
  - Party Satisfaction Score (0-100)
- **Dual-Party Ratings**: Both plaintiffs and defendants can submit independent ratings for resolved cases
- **Aggregate Reputation Metrics**: Automatic calculation of average scores across all cases
- **Status Management**: Arbitrators can activate/deactivate their profiles
- **Transparent History**: Immutable record of all cases and ratings on-chain
- **Rating Validation**: Ensures only case parties can rate and prevents duplicate ratings
- **Minimum Case Threshold**: Configurable minimum cases required for reliable ratings

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Contract Version**: 1.0.0
- **Score Range**: 0-100 for all metrics
- **Maximum Cases Tracked**: 100 (expandable via contract modification)
- **Default Minimum Cases for Rating**: 3

### Data Structures

#### Arbitrators Map
Stores arbitrator profiles with aggregate performance metrics:
- `total-cases`: Total number of cases assigned
- `resolved-cases`: Number of resolved cases
- `avg-impartiality-score`: Average impartiality rating
- `avg-precedent-score`: Average precedent consistency rating
- `avg-satisfaction-score`: Average satisfaction rating
- `overall-score`: Combined average of all three metrics
- `active`: Current status (active/inactive)
- `registered-at`: Block height at registration

#### Cases Map
Records individual arbitration case details:
- `arbitrator`: Principal address of assigned arbitrator
- `plaintiff`: Principal address of plaintiff
- `defendant`: Principal address of defendant
- `case-description`: ASCII string description (max 256 characters)
- `resolved`: Resolution status
- `resolution-time`: Block height when resolved
- `created-at`: Block height when created

#### Case Ratings Map
Stores individual ratings from parties:
- `impartiality-score`: Rating for arbitrator impartiality (0-100)
- `precedent-score`: Rating for precedent consistency (0-100)
- `satisfaction-score`: Rating for overall satisfaction (0-100)
- `comments`: ASCII string feedback (max 256 characters)
- `rated-at`: Block height when submitted

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) v18 or higher
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ArbitratorScore
```

2. Install dependencies:
```bash
cd ArbitratorScore_contract
npm install
```

3. Verify installation:
```bash
clarinet --version
```

### Running Tests

Execute the test suite:
```bash
npm test
```

Run tests with coverage report:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Registering as an Arbitrator

```clarity
(contract-call? .ArbitratorScore register-arbitrator)
```

### Creating an Arbitration Case

```clarity
(contract-call? .ArbitratorScore create-case
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; arbitrator
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG  ;; plaintiff
  'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC  ;; defendant
  "Contract dispute over payment terms"          ;; description
)
```

### Resolving a Case

Only the assigned arbitrator can mark a case as resolved:

```clarity
(contract-call? .ArbitratorScore resolve-case u1)  ;; case-id
```

### Submitting a Rating

After case resolution, both parties can submit ratings:

```clarity
(contract-call? .ArbitratorScore submit-rating
  u1    ;; case-id
  u85   ;; impartiality score
  u90   ;; precedent score
  u80   ;; satisfaction score
  "Fair and thorough arbitration process"  ;; comments
)
```

### Querying Arbitrator Information

Get complete arbitrator profile:

```clarity
(contract-call? .ArbitratorScore get-arbitrator
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
)
```

Get overall score only:

```clarity
(contract-call? .ArbitratorScore get-arbitrator-overall-score
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
)
```

### Checking Case Details

```clarity
(contract-call? .ArbitratorScore get-case u1)
```

### Verifying Rating Status

Check if a party has already rated a case:

```clarity
(contract-call? .ArbitratorScore has-party-rated
  u1  ;; case-id
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG  ;; party address
)
```

## Contract Functions Documentation

### Public Functions

#### `register-arbitrator`
Registers the caller as an arbitrator in the system.

- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Errors**: `err-already-exists` if already registered

#### `deactivate-arbitrator`
Deactivates the caller's arbitrator status (does not delete registration).

- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Errors**: `err-not-found` if not registered

#### `reactivate-arbitrator`
Reactivates a previously deactivated arbitrator status.

- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Errors**: `err-not-found` if not registered

#### `create-case`
Creates a new arbitration case.

- **Parameters**:
  - `arbitrator` (principal): Address of assigned arbitrator
  - `plaintiff` (principal): Address of plaintiff
  - `defendant` (principal): Address of defendant
  - `description` (string-ascii 256): Case description
- **Returns**: `(response uint uint)` - Returns case ID on success
- **Errors**:
  - `err-not-found` if arbitrator not registered
  - `err-unauthorized` if arbitrator is inactive

#### `resolve-case`
Marks a case as resolved (only callable by assigned arbitrator).

- **Parameters**:
  - `case-id` (uint): ID of the case to resolve
- **Returns**: `(response bool uint)`
- **Errors**:
  - `err-not-found` if case doesn't exist
  - `err-unauthorized` if caller is not the assigned arbitrator
  - `err-already-exists` if case already resolved

#### `submit-rating`
Submits a rating for a resolved case (only callable by case parties).

- **Parameters**:
  - `case-id` (uint): ID of the case
  - `impartiality` (uint): Impartiality score (0-100)
  - `precedent` (uint): Precedent consistency score (0-100)
  - `satisfaction` (uint): Satisfaction score (0-100)
  - `comments` (string-ascii 256): Written feedback
- **Returns**: `(response bool uint)`
- **Errors**:
  - `err-not-found` if case doesn't exist
  - `err-not-party` if caller is not plaintiff or defendant
  - `err-case-not-resolved` if case not yet resolved
  - `err-already-rated` if caller already submitted rating
  - `err-invalid-score` if any score is outside 0-100 range

#### `set-min-cases-for-rating`
Updates the minimum number of cases required for reliable ratings (owner only).

- **Parameters**:
  - `new-min` (uint): New minimum case threshold
- **Returns**: `(response bool uint)`
- **Errors**: `err-owner-only` if caller is not contract owner

### Read-Only Functions

#### `get-arbitrator`
Retrieves complete arbitrator profile and statistics.

- **Parameters**:
  - `arbitrator` (principal): Address of arbitrator
- **Returns**: `(response {...} uint)` - Full arbitrator data structure
- **Errors**: `err-not-found` if arbitrator not registered

#### `get-case`
Retrieves case details.

- **Parameters**:
  - `case-id` (uint): ID of the case
- **Returns**: `(response {...} uint)` - Full case data structure
- **Errors**: `err-not-found` if case doesn't exist

#### `get-case-rating`
Retrieves a specific rating for a case from a party.

- **Parameters**:
  - `case-id` (uint): ID of the case
  - `rater` (principal): Address of the rating party
- **Returns**: `(response {...} uint)` - Rating data structure
- **Errors**: `err-not-found` if rating doesn't exist

#### `has-party-rated`
Checks if a party has submitted a rating for a case.

- **Parameters**:
  - `case-id` (uint): ID of the case
  - `party` (principal): Address of the party
- **Returns**: `(response bool uint)`

#### `get-arbitrator-overall-score`
Retrieves only the overall score for an arbitrator.

- **Parameters**:
  - `arbitrator` (principal): Address of arbitrator
- **Returns**: `(response uint uint)`
- **Errors**: `err-not-found` if arbitrator not registered

#### `is-arbitrator-active`
Checks if an arbitrator is currently active.

- **Parameters**:
  - `arbitrator` (principal): Address of arbitrator
- **Returns**: `(response bool uint)`
- **Errors**: `err-not-found` if arbitrator not registered

#### `get-next-case-id`
Returns the next case ID that will be assigned.

- **Parameters**: None
- **Returns**: `(response uint uint)`

#### `get-min-cases-threshold`
Returns the minimum number of cases required for reliable ratings.

- **Parameters**: None
- **Returns**: `(response uint uint)`

## Deployment Guide

### Local Deployment (Testnet)

1. Configure your deployment settings in `Clarinet.toml`

2. Start a local Clarinet console:
```bash
clarinet console
```

3. Deploy the contract:
```clarity
(contract-call? .ArbitratorScore register-arbitrator)
```

### Testnet Deployment

1. Configure your testnet account in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --network testnet
```

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deployments apply --network mainnet
```

4. Verify the deployment:
```bash
clarinet deployments verify --network mainnet
```

## Security Notes

### Access Control

- **Owner-Only Functions**: `set-min-cases-for-rating` can only be called by the contract deployer
- **Arbitrator-Only Functions**: Only the assigned arbitrator can resolve their cases
- **Party-Only Functions**: Only plaintiffs and defendants can rate cases they're involved in

### Data Validation

- All scores are validated to be within the 0-100 range
- Arbitrator must be registered and active to receive new cases
- Cases must be resolved before accepting ratings
- Duplicate ratings from the same party are prevented

### Limitations

- Maximum 100 cases can be efficiently processed for score calculations due to fold iteration limits
- Case descriptions and comments are limited to 256 ASCII characters
- Once submitted, ratings cannot be modified or deleted
- Resolution status cannot be reversed once set

### Best Practices

1. **Arbitrator Registration**: Verify arbitrator credentials off-chain before assigning cases
2. **Case Documentation**: Use case descriptions to reference off-chain documentation
3. **Rating Guidelines**: Establish clear rating criteria for consistency
4. **Dispute Resolution**: Implement off-chain processes for rating disputes
5. **Regular Audits**: Monitor arbitrator scores and case resolution rates
6. **Active Status**: Arbitrators should deactivate when temporarily unavailable

### Known Considerations

- The contract stores up to 100 case IDs for fold operations; contracts handling more cases should implement pagination
- Block height is used for timestamps; actual time can be approximated (Stacks block time ~10 minutes)
- Ratings are permanent and cannot be appealed through the contract
- The overall score is a simple average; consider weighted scoring for future versions

## Error Codes

- `u100` - `err-owner-only`: Operation restricted to contract owner
- `u101` - `err-not-found`: Requested entity does not exist
- `u102` - `err-already-exists`: Entity already exists or action already completed
- `u103` - `err-invalid-score`: Score outside valid range (0-100)
- `u104` - `err-unauthorized`: Caller not authorized for this operation
- `u105` - `err-case-not-resolved`: Case must be resolved before this operation
- `u106` - `err-already-rated`: Party has already submitted a rating
- `u107` - `err-not-party`: Caller is not a party to this case

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## License

ISC

## Support

For questions, issues, or feature requests, please open an issue in the repository.

## Acknowledgments

Built with the Stacks blockchain and Clarity smart contract language, leveraging the Clarinet development framework for testing and deployment.
