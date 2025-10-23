# Proof of Existence - Blockchain Notary

A Clarity smart contract for the Stacks blockchain that allows users to prove document existence at a specific point in time without revealing the document content.

## Overview

This notary service stores cryptographic hashes (SHA-256) of documents on the blockchain, creating immutable proof that a document existed at a particular block height. Only the hash is stored - never the actual document content.

## Features

- **Document Notarization**: Store document hashes with timestamp proof
- **Metadata Support**: Attach optional metadata (filename, description, up to 256 chars)
- **Ownership Transfer**: Transfer document ownership to another principal
- **Revocation**: Invalidate/revoke notarized documents
- **Batch Operations**: Notarize up to 10 documents in one transaction
- **User Tracking**: Query all documents notarized by a user
- **Event Logging**: All operations emit events for off-chain monitoring

## Quick Start

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm

### Installation

```bash
cd proof_exist
npm install
```

### Verify Contract

```bash
clarinet check
```

### Run Tests

```bash
npm test
```

## Usage Examples

### Notarize a Document

```clarity
;; Simple notarization
(contract-call? .proof_of_exist notarize 0x1234567890abcdef...)

;; With metadata
(contract-call? .proof_of_exist notarize-with-metadata
    0x1234567890abcdef...
    (some "contract-v1.pdf"))
```

### Verify Document

```clarity
;; Check if document exists and is active
(contract-call? .proof_of_exist verify-document 0x1234567890abcdef...)

;; Get full document details
(contract-call? .proof_of_exist get-document 0x1234567890abcdef...)
```

### Transfer Ownership

```clarity
(contract-call? .proof_of_exist transfer-ownership
    0x1234567890abcdef...
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Revoke Document

```clarity
(contract-call? .proof_of_exist revoke 0x1234567890abcdef...)
```

### Batch Notarize

```clarity
(contract-call? .proof_of_exist batch-notarize
    (list 0x1234... 0x5678... 0x9abc...))
```

## Public Functions

| Function | Description |
|----------|-------------|
| `notarize` | Notarize a document hash |
| `notarize-with-metadata` | Notarize with optional metadata |
| `transfer-ownership` | Transfer document to new owner |
| `revoke` | Revoke/invalidate a document |
| `batch-notarize` | Notarize multiple documents (max 10) |

## Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-document` | Get full document details |
| `verify-document` | Check if document exists and is active |
| `is-document-owner` | Verify ownership |
| `is-revoked` | Check revocation status |
| `get-total-notarizations` | Get system-wide stats |
| `get-user-document-count` | Count user's documents |
| `get-user-document-at-index` | Get user's document by index |
| `verify-and-get-document` | Verify and get details in one call |

## Error Codes

- `u100` - Document already notarized
- `u101` - Document not found
- `u102` - Not authorized (not owner)
- `u103` - Document already revoked
- `u104` - Invalid metadata (exceeds 256 chars)

## Use Cases

- **Legal Documents**: Prove contracts existed at signing time
- **Intellectual Property**: Timestamp creative works
- **Academic Records**: Verify diploma authenticity
- **Supply Chain**: Document product certifications
- **Digital Assets**: Prove ownership at specific dates

## Security Considerations

- Documents cannot be notarized twice (same hash)
- Only owners can transfer or revoke documents
- Revoked documents cannot be transferred
- All operations are permanently logged on-chain

## Development

```bash
# Watch mode for testing
npm run test:watch

# Coverage report
npm run test:report
```

## License

ISC

## Resources

- [Stacks Documentation](https://docs.stacks.co)
- [Clarity Language](https://docs.stacks.co/clarity)
- [Clarinet SDK](https://docs.hiro.so/stacks/clarinet-js-sdk)
