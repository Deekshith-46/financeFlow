# Phase 9 Sync Audit

## Existing behavior

- Flutter stores users, categories and transactions in three Hive CE JSON-map boxes via `DatabaseService`.
- Income/expense repositories persist transactions by UUID and store a `userId`; providers read only records for the current authenticated `UserModel.id`.
- Existing category and transaction write methods replace JSON maps, so sync metadata must be merged/preserved when records are rewritten.
- The Flutter API service securely stores access/refresh tokens, but currently does not rotate expired access tokens automatically.
- The backend has authenticated, owner-scoped CRUD and analytics APIs, but no sync endpoints, stable client IDs, idempotency receipts, per-user change cursor, or tombstone/change log.
- Existing local account IDs are local UUIDs; backend IDs are Mongo ObjectIds. Existing local financial records cannot be associated with a cloud account safely by assumption.

## Safe migration rule

Existing Hive records remain untouched and local-only until the user explicitly associates/migrates them to a cloud account. The sync engine only pushes records created/edited through cloud-authenticated workflows and tags every queued operation with the authenticated cloud user ID. Login as another account must never process another user's queue.

## Phase 9 implementation plan

1. Add a separate persistent Hive outbox box and additive sync metadata fields; legacy records default to local-only, with stable IDs derived from their current UUIDs.
2. Enqueue operations only after local writes commit. Retain every operation until a server acknowledgement; persist retries/errors.
3. Add authenticated, owner-scoped backend push/pull/status APIs. Push uses operation IDs for deduplication and record versions for conflicts. Pull uses a per-user server sequence and includes tombstones.
4. Add a serialized sync coordinator with refresh-on-401, push acknowledgements, pull/merge, connectivity and resume triggers, and manual sync.
5. Surface a small status indicator and a manual sync action using existing profile/dashboard UI.
6. Test outbox persistence, offline/retry behavior, idempotency, ownership, cursor/tombstones, conflicts and legacy local-only preservation.
