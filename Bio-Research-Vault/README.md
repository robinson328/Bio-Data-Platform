# Biological Data Analytics Platform

A secure, decentralized platform built on Stacks blockchain for storing, sharing, and analyzing biological research data. This smart contract enables researchers to register datasets, control access, collaborate with peers, and maintain a reputation system.

## Overview

The Biological Data Analytics Platform facilitates data sharing and collaboration in the research community through blockchain-based access control, payment systems, and reputation tracking. Researchers can monetize their datasets while maintaining control over who accesses their work.

## Features

### Dataset Management
- Register biological datasets with metadata and access controls
- Set datasets as public or private with custom pricing
- Update visibility and access pricing
- Verify datasets through platform administration
- Track total accesses and usage metrics

### Access Control System
- Time-based access grants with expiration
- Automated payment distribution between dataset owners and platform
- Track access history and payment records
- Public datasets available to all users
- Private datasets require payment for access

### Analysis Requests
- Submit analysis requests for datasets
- Track analysis status (pending, completed)
- Store analysis results on-chain via hash references
- Link analysts to completed work

### Collaboration Features
- Share datasets with collaborators
- Granular permissions (read, analyze, share)
- Revoke sharing access
- Track sharing history

### Citation System
- Record dataset citations
- Track citation counts
- Maintain citation timestamps
- Build research provenance

### Reputation System
- Track datasets contributed per researcher
- Record completed analyses
- Calculate total earnings
- Verification status for researchers

## Constants

### Error Codes
- `ERR-NOT-AUTHORIZED` (u100): Unauthorized access attempt
- `ERR-DATASET-NOT-FOUND` (u101): Dataset does not exist
- `ERR-ALREADY-EXISTS` (u102): Resource already exists
- `ERR-INVALID-PARAMETERS` (u103): Invalid input parameters
- `ERR-ACCESS-DENIED` (u104): Access permission denied
- `ERR-INVALID-STATUS` (u105): Invalid status for operation
- `ERR-ANALYSIS-NOT-FOUND` (u106): Analysis request not found
- `ERR-ALREADY-SHARED` (u107): Dataset already shared with collaborator
- `ERR-NOT-SHARED` (u108): No sharing relationship exists
- `ERR-INVALID-AMOUNT` (u109): Invalid payment amount
- `ERR-TRANSFER-FAILED` (u110): STX transfer failed
- `ERR-INVALID-RECIPIENT` (u111): Invalid recipient address

### Platform Settings
- Platform fee: 2.5% of access payments
- Minimum data price: 1,000,000 micro-STX (1 STX)
- Maximum platform fee: 10%

## Data Structures

### Dataset
```clarity
{
    owner: principal,
    data-hash: (string-ascii 64),
    metadata-uri: (string-utf8 256),
    data-type: (string-ascii 50),
    sample-count: uint,
    created-at: uint,
    is-public: bool,
    access-price: uint,
    total-accesses: uint,
    is-verified: bool
}
```

### Dataset Access
```clarity
{
    granted-at: uint,
    expires-at: uint,
    access-count: uint,
    payment-made: uint
}
```

### Analysis Request
```clarity
{
    requester: principal,
    dataset-id: uint,
    analysis-type: (string-ascii 50),
    parameters: (string-utf8 500),
    status: (string-ascii 20),
    result-hash: (optional (string-ascii 64)),
    requested-at: uint,
    completed-at: (optional uint),
    analyst: (optional principal)
}
```

### Researcher Reputation
```clarity
{
    datasets-contributed: uint,
    analyses-completed: uint,
    total-earnings: uint,
    verification-status: bool
}
```

### Shared Dataset
```clarity
{
    can-read: bool,
    can-analyze: bool,
    can-share: bool,
    shared-at: uint
}
```

### Data Citation
```clarity
{
    citation-count: uint,
    first-cited-at: uint
}
```

## Public Functions

### register-dataset
Register a new biological dataset on the platform.

**Parameters:**
- `data-hash` (string-ascii 64): Hash of the dataset
- `metadata-uri` (string-utf8 256): URI to dataset metadata
- `data-type` (string-ascii 50): Type of biological data
- `sample-count` (uint): Number of samples in dataset
- `is-public` (bool): Whether dataset is publicly accessible
- `access-price` (uint): Price in micro-STX for access (minimum 1 STX for private datasets)

**Returns:** `(response uint uint)` - Dataset ID on success

**Validation:**
- All string parameters must be non-empty
- Sample count must be greater than 0
- Private datasets must have price >= minimum data price
- Private datasets must have price > 0

### request-dataset-access
Request time-limited access to a private dataset.

**Parameters:**
- `dataset-id` (uint): ID of the dataset
- `duration-blocks` (uint): Number of blocks access should last

**Returns:** `(response bool uint)`

**Requirements:**
- Dataset must exist and be private
- Requester cannot be the dataset owner
- No existing access for requester
- Payment of access-price in STX

**Payment Distribution:**
- Platform fee (2.5%) sent to contract owner
- Remainder sent to dataset owner

### submit-analysis-request
Submit a request to analyze a dataset.

**Parameters:**
- `dataset-id` (uint): ID of the dataset to analyze
- `analysis-type` (string-ascii 50): Type of analysis
- `parameters` (string-utf8 500): Analysis parameters in JSON or structured format

**Returns:** `(response uint uint)` - Analysis request ID

**Requirements:**
- Must have access to the dataset
- Valid analysis type and parameters

### complete-analysis-request
Mark an analysis request as completed with results.

**Parameters:**
- `request-id` (uint): ID of the analysis request
- `result-hash` (string-ascii 64): Hash of analysis results

**Returns:** `(response bool uint)`

**Authorization:**
- Dataset owner or contract owner only
- Request must be in pending status

### share-dataset-with-collaborator
Share a dataset with another researcher.

**Parameters:**
- `dataset-id` (uint): ID of the dataset
- `collaborator` (principal): Address of collaborator
- `can-read` (bool): Grant read permission
- `can-analyze` (bool): Grant analysis permission
- `can-share` (bool): Grant sharing permission

**Returns:** `(response bool uint)`

**Requirements:**
- Must be dataset owner
- Collaborator must be valid standard principal
- Cannot share with self
- No existing sharing relationship

### revoke-dataset-sharing
Revoke sharing access from a collaborator.

**Parameters:**
- `dataset-id` (uint): ID of the dataset
- `collaborator` (principal): Address of collaborator

**Returns:** `(response bool uint)`

**Requirements:**
- Must be dataset owner
- Existing sharing relationship must exist

### update-dataset-visibility
Change whether a dataset is public or private.

**Parameters:**
- `dataset-id` (uint): ID of the dataset
- `is-public` (bool): New visibility status

**Returns:** `(response bool uint)`

**Authorization:** Dataset owner only

### update-access-price
Update the access price for a dataset.

**Parameters:**
- `dataset-id` (uint): ID of the dataset
- `new-price` (uint): New price in micro-STX

**Returns:** `(response bool uint)`

**Requirements:**
- Must be dataset owner
- Price must meet minimum threshold

### verify-dataset
Mark a dataset as verified by platform administrators.

**Parameters:**
- `dataset-id` (uint): ID of the dataset to verify

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

### cite-dataset
Record a citation from one dataset to another.

**Parameters:**
- `citing-dataset-id` (uint): ID of dataset making the citation
- `cited-dataset-id` (uint): ID of dataset being cited

**Returns:** `(response bool uint)`

**Requirements:**
- Must own the citing dataset
- Cannot cite self
- Increments citation count if already cited

### update-platform-fee
Update the platform fee percentage.

**Parameters:**
- `new-fee-percentage` (uint): New fee in basis points (e.g., 250 = 2.5%)

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

**Limits:** Maximum 10% (1000 basis points)

### update-min-data-price
Update the minimum price for dataset access.

**Parameters:**
- `new-min-price` (uint): New minimum price in micro-STX

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

### record-access-usage
Record that a researcher accessed a dataset.

**Parameters:**
- `dataset-id` (uint): ID of the dataset

**Returns:** `(response bool uint)`

**Requirements:**
- Must have valid, non-expired access
- Increments access count

## Read-Only Functions

### get-dataset
Retrieve dataset information by ID.

**Parameters:**
- `dataset-id` (uint): Dataset ID

**Returns:** `(response dataset-object uint)`

### get-dataset-access
Get access information for a specific researcher and dataset.

**Parameters:**
- `dataset-id` (uint): Dataset ID
- `researcher` (principal): Researcher address

**Returns:** `(response (optional access-object) uint)`

### get-analysis-request
Retrieve analysis request details.

**Parameters:**
- `request-id` (uint): Analysis request ID

**Returns:** `(response analysis-object uint)`

### get-researcher-reputation
Get reputation metrics for a researcher.

**Parameters:**
- `researcher` (principal): Researcher address

**Returns:** `(response reputation-object uint)`

### has-dataset-access
Check if a researcher has access to a dataset.

**Parameters:**
- `dataset-id` (uint): Dataset ID
- `researcher` (principal): Researcher address

**Returns:** `bool`

**Returns true if:**
- Researcher is the dataset owner
- Dataset is public
- Researcher has valid, non-expired paid access

### get-shared-access
Get sharing permissions for a collaborator.

**Parameters:**
- `owner` (principal): Dataset owner
- `collaborator` (principal): Collaborator address
- `dataset-id` (uint): Dataset ID

**Returns:** `(response (optional shared-object) uint)`

### get-platform-fee-percentage
Get the current platform fee percentage.

**Returns:** `(response uint uint)`

### calculate-platform-fee
Calculate the platform fee for a given amount.

**Parameters:**
- `amount` (uint): Payment amount in micro-STX

**Returns:** `(response uint uint)`

### get-citation-info
Get citation information between two datasets.

**Parameters:**
- `citing-dataset` (uint): Citing dataset ID
- `cited-dataset` (uint): Cited dataset ID

**Returns:** `(response (optional citation-object) uint)`