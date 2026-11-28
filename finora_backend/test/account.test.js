/**
 * Account API integration tests — Phase 11
 *
 * Uses Node.js built-in test runner + mongodb-memory-server.
 * Run:  node --test --require ./test/env-setup.js test/account.test.js
 *
 * What is tested:
 *  1. Unauthenticated requests are rejected (401).
 *  2. Create account — required fields, correct response shape.
 *  3. Create account with optional fields (accountNumberLastFour, description).
 *  4. Multiple accounts of the same type for one user.
 *  5. List accounts — returns only the authenticated user's accounts.
 *  6. List accounts — ?archived=false excludes archived accounts.
 *  7. Get account by ID — 404 for another user's account.
 *  8. Update account (PUT) — increments version.
 *  9. Update account — 404 for another user's account.
 * 10. Archive via PUT — isArchived reflects correctly.
 * 11. Delete account without linked transactions — 204 soft-delete.
 * 12. Delete account auto-archives when transactions exist (Phase 12 wire-up stub).
 * 13. Idempotent create — same clientId returns existing record with 200.
 * 14. Summary endpoint — returns zero balance when no transactions.
 * 15. Account ownership — user B cannot access user A's account.
 * 16. Validation — missing required fields returns 400.
 * 17. Validation — invalid accountType returns 400.
 * 18. Validation — accountNumberLastFour must be exactly 4 digits.
 * 19. Sync push CREATE + idempotency for account entity.
 * 20. Sync pull includes account changes after create.
 * 21. Opening balance migration — preserves backup, computes delta report, removes legacy fields.
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { MongoMemoryServer } from 'mongodb-memory-server';
import { createApp } from '../src/app.js';
import { connectDatabase, disconnectDatabase } from '../src/config/database.js';
import { Account } from '../src/models/account.model.js';
import { AccountOpeningBalanceBackup } from '../src/models/account-opening-balance-backup.model.js';
import { migrateAccountsOpeningBalance } from '../src/scripts/migrate-remove-opening-balance.js';

// ── Test state ────────────────────────────────────────────────────────────────

let mongoServer;
let agent;

// Credentials for the primary test user (Alice) and a second user (Bob).
const alice = {
  username   : `alice_acc_${Date.now()}`,
  email      : `alice_acc_${Date.now()}@example.test`,
  password   : 'StrongPass123',
  displayName: 'Alice Account',
};
const bob = {
  username   : `bob_acc_${Date.now()}`,
  email      : `bob_acc_${Date.now()}@example.test`,
  password   : 'StrongPass123',
  displayName: 'Bob Account',
};

let aliceToken;
let bobToken;

// ── Lifecycle ─────────────────────────────────────────────────────────────────

test.before(async () => {
  mongoServer = await MongoMemoryServer.create({ replSet: { count: 1 } });
  const uri = mongoServer.getUri('finora_account_test');
  process.env.MONGODB_URI = uri;
  await connectDatabase(uri);
  agent = request.agent(createApp());

  // Register Alice.
  const aliceRes = await agent
    .post('/api/v1/auth/register')
    .send(alice)
    .expect(201);
  aliceToken = aliceRes.body.data.accessToken;

  // Register Bob.
  const bobRes = await agent
    .post('/api/v1/auth/register')
    .send(bob)
    .expect(201);
  bobToken = bobRes.body.data.accessToken;
});

test.after(async () => {
  await disconnectDatabase();
  await mongoServer.stop();
});

// ── Helper ────────────────────────────────────────────────────────────────────

function minimalAccount(overrides = {}) {
  return {
    accountName            : 'HDFC Savings',
    accountType            : 'SAVINGS',
    currency               : 'INR',
    ...overrides,
  };
}

// ── Tests ─────────────────────────────────────────────────────────────────────

test('1. unauthenticated GET /accounts returns 401', async () => {
  const res = await agent.get('/api/v1/accounts').expect(401);
  assert.ok(res.body.error);
});

test('2. create account — minimal required fields, correct response shape', async () => {
  const res = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount())
    .expect(201);

  const { data } = res.body;
  assert.ok(data.id, 'id present');
  assert.equal(data.accountName, 'HDFC Savings');
  assert.equal(data.accountType, 'SAVINGS');
  assert.equal(data.currency, 'INR');
  assert.equal(data.openingBalanceMinorUnits, undefined);
  assert.equal(data.openingBalanceDate, undefined);
  assert.equal(data.isArchived, false);
  assert.equal(data.isActive, true);
  assert.equal(data.version, 1);
  assert.ok(data.clientId, 'clientId assigned');
  assert.strictEqual(data.deletedAt, null);
  assert.ok(data.createdAt);
});

test('3. create account with optional fields', async () => {
  const res = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({
      accountName            : 'SBI Savings',
      institutionName        : 'State Bank of India',
      accountNumberLastFour  : '4321',
      description            : 'Primary savings account',
      notes                  : 'Set up for auto-debit.',
      iconCodePoint          : 0xe559,
      colorValue             : 0xff43b78b,
    }))
    .expect(201);

  const { data } = res.body;
  assert.equal(data.institutionName, 'State Bank of India');
  assert.equal(data.accountNumberLastFour, '4321');
  assert.equal(data.description, 'Primary savings account');
});

test('4. multiple accounts of the same type for one user', async () => {
  for (const name of ['ICICI Savings', 'Axis Savings', 'Kotak Savings']) {
    await agent
      .post('/api/v1/accounts')
      .set('Authorization', `Bearer ${aliceToken}`)
      .send(minimalAccount({ accountName: name }))
      .expect(201);
  }

  const listRes = await agent
    .get('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);

  const savingsAccounts = listRes.body.data.filter(
    (a) => a.accountType === 'SAVINGS',
  );
  assert.ok(savingsAccounts.length >= 4, 'At least 4 SAVINGS accounts exist');
});

test('5. list accounts — returns only authenticated user accounts', async () => {
  // Bob creates one account.
  await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${bobToken}`)
    .send(minimalAccount({ accountName: 'Bob Cash' }))
    .expect(201);

  const aliceList = await agent
    .get('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);

  const bobList = await agent
    .get('/api/v1/accounts')
    .set('Authorization', `Bearer ${bobToken}`)
    .expect(200);

  // None of Alice's accounts appear in Bob's list and vice-versa.
  const aliceIds = new Set(aliceList.body.data.map((a) => a.id));
  for (const acc of bobList.body.data) {
    assert.ok(!aliceIds.has(acc.id), 'Bob must not see Alice account');
  }
});

test('6. list accounts — ?archived=false excludes archived accounts', async () => {
  // Create and then archive an account.
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'To-Be-Archived' }))
    .expect(201);

  const id = createRes.body.data.id;

  await agent
    .put(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({ isArchived: true, isActive: false })
    .expect(200);

  const withArchived = await agent
    .get('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);

  const withoutArchived = await agent
    .get('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ archived: 'false' })
    .expect(200);

  const archived = withArchived.body.data.filter((a) => a.id === id);
  const excluded = withoutArchived.body.data.filter((a) => a.id === id);

  assert.equal(archived.length, 1, 'Archived account appears without filter');
  assert.equal(excluded.length, 0, 'Archived account hidden with archived=false');
});

test('7. GET /accounts/:id — 404 when requesting another user account', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Alice Private' }))
    .expect(201);

  const id = createRes.body.data.id;

  await agent
    .get(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${bobToken}`)
    .expect(404);
});

test('8. PUT /accounts/:id — updates fields and increments version', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Updatable Account' }))
    .expect(201);

  const id = createRes.body.data.id;

  const updateRes = await agent
    .put(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      accountName    : 'Updated Account Name',
      institutionName: 'HDFC Bank',
      description    : 'Updated description',
    })
    .expect(200);

  const { data } = updateRes.body;
  assert.equal(data.accountName, 'Updated Account Name');
  assert.equal(data.institutionName, 'HDFC Bank');
  assert.equal(data.version, 2, 'Version must increment on update');
});

test('9. PUT /accounts/:id — 404 when updating another user account', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Alice Only' }))
    .expect(201);

  const id = createRes.body.data.id;

  await agent
    .put(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${bobToken}`)
    .send({ accountName: 'Hijacked' })
    .expect(404);
});

test('10. archive via PUT — isArchived flag stored correctly', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Archive Me' }))
    .expect(201);

  const id = createRes.body.data.id;

  const archiveRes = await agent
    .put(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({ isArchived: true, isActive: false })
    .expect(200);

  assert.equal(archiveRes.body.data.isArchived, true);
  assert.equal(archiveRes.body.data.isActive, false);

  // Restore.
  const restoreRes = await agent
    .put(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({ isArchived: false, isActive: true })
    .expect(200);

  assert.equal(restoreRes.body.data.isArchived, false);
  assert.equal(restoreRes.body.data.isActive, true);
});

test('11. DELETE /accounts/:id — soft-deletes with 204 when no transactions', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Deletable Account' }))
    .expect(201);

  const id = createRes.body.data.id;

  await agent
    .delete(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(204);

  // Confirm soft-deleted account is no longer visible.
  await agent
    .get(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(404);
});

test('12. DELETE /accounts/:id — 404 when deleting another user account', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Protected Account' }))
    .expect(201);

  const id = createRes.body.data.id;

  await agent
    .delete(`/api/v1/accounts/${id}`)
    .set('Authorization', `Bearer ${bobToken}`)
    .expect(404);
});

test('13. idempotent create — same clientId returns 200 with existing record', async () => {
  const clientId = randomUUID();

  const first = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ clientId, accountName: 'Idempotent Account' }))
    .expect(201);

  const second = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ clientId, accountName: 'Idempotent Account Again' }))
    .expect(200); // 200 = already exists

  assert.equal(first.body.data.id, second.body.data.id, 'Same id returned');
  assert.equal(
    second.body.data.accountName,
    'Idempotent Account',
    'Original name preserved',
  );
});

test('14. GET /accounts/:id/summary — starts at zero when no transactions', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({
      accountName: 'Summary Account',
    }))
    .expect(201);

  const id = createRes.body.data.id;

  const summaryRes = await agent
    .get(`/api/v1/accounts/${id}/summary`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);

  const { data } = summaryRes.body;
  assert.equal(data.openingBalanceMinorUnits, undefined);
  assert.equal(data.openingBalanceDate, undefined);
  assert.equal(data.currentBalanceMinorUnits, 0, 'Balance starts at zero when no transactions');
  assert.equal(data.totalIncomeMinorUnits, 0);
  assert.equal(data.totalExpenseMinorUnits, 0);
  assert.equal(data.transactionCount, 0);
});

test('15. account ownership — user B cannot access user A summary', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Alice Summary Only' }))
    .expect(201);

  const id = createRes.body.data.id;

  await agent
    .get(`/api/v1/accounts/${id}/summary`)
    .set('Authorization', `Bearer ${bobToken}`)
    .expect(404);
});

test('16. validation — missing accountName returns 400 and legacy openingBalance fields are rejected', async () => {
  const res = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      accountType: 'SAVINGS',
      currency   : 'INR',
    })
    .expect(400);

  assert.ok(res.body.error);

  await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      accountName             : 'Legacy Rejected',
      accountType             : 'SAVINGS',
      currency                : 'INR',
      openingBalanceMinorUnits: 1000,
    })
    .expect(400);
});

test('17. validation — invalid accountType returns 400', async () => {
  await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountType: 'CREDIT_CARD' }))
    .expect(400);
});

test('18. validation — accountNumberLastFour must be 4 digits', async () => {
  await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountNumberLastFour: '12' })) // too short
    .expect(400);

  await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountNumberLastFour: 'ABCD' })) // non-digits
    .expect(400);
});

test('19. sync push CREATE account — idempotency + version 1', async () => {
  const clientId   = randomUUID();
  const operationId = randomUUID();

  const push1 = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [{
        operationId,
        entityType  : 'account',
        clientId,
        operation   : 'CREATE',
        baseVersion : 0,
        payload     : {
          accountName            : 'Sync Savings',
          accountType            : 'SAVINGS',
          currency               : 'INR',
        },
      }],
    })
    .expect(200);

  const r1 = push1.body.data.results[0];
  assert.equal(r1.status, 'synced');
  assert.equal(r1.entityType, 'account');
  assert.equal(r1.clientId, clientId);
  assert.equal(r1.version, 1);
  assert.ok(r1.serverId);

  // Idempotent push with same operationId.
  const push2 = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [{
        operationId,
        entityType  : 'account',
        clientId,
        operation   : 'CREATE',
        baseVersion : 0,
        payload     : {
          accountName            : 'Sync Savings Duplicate',
          accountType            : 'SAVINGS',
          currency               : 'INR',
        },
      }],
    })
    .expect(200);

  const r2 = push2.body.data.results[0];
  assert.equal(r2.serverId, r1.serverId, 'Idempotent: same serverId returned');
});

test('20. sync pull includes account changes after create via sync push', async () => {
  const clientId   = randomUUID();
  const operationId = randomUUID();

  await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [{
        operationId,
        entityType  : 'account',
        clientId,
        operation   : 'CREATE',
        baseVersion : 0,
        payload     : {
          accountName            : 'Pull Test Account',
          accountType            : 'DIGITAL_WALLET',
          currency               : 'INR',
        },
      }],
    })
    .expect(200);

  const pull = await agent
    .get('/api/v1/sync/pull')
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ cursor: 0, limit: 50 })
    .expect(200);

  const accountChange = pull.body.data.changes.find(
    (c) => c.clientId === clientId && c.entityType === 'account',
  );

  assert.ok(accountChange, 'Account change present in pull response');
  assert.equal(accountChange.operation, 'UPSERT');
  assert.equal(accountChange.data.accountName, 'Pull Test Account');
  assert.equal(accountChange.data.accountType, 'DIGITAL_WALLET');
});

test('21. migrateAccountsOpeningBalance — saves recoverable backup, reports delta, strips fields', async () => {
  const createRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send(minimalAccount({ accountName: 'Legacy SBI Migration' }))
    .expect(201);
  const accId = createRes.body.data.id;

  // Simulate legacy DB record having openingBalanceMinorUnits & openingBalanceDate
  const accDoc = await Account.findById(accId);
  await Account.collection.updateOne(
    { _id: accDoc._id },
    {
      $set: {
        openingBalanceMinorUnits: 2500000, // ₹25,000
        openingBalanceDate: new Date('2026-01-01T00:00:00.000Z'),
      },
    },
  );

  const report = await migrateAccountsOpeningBalance({ userId: accDoc.userId });
  assert.equal(report.inspectedCount, 1);
  assert.equal(report.backedUpCount, 1);
  assert.equal(report.affectedNonZeroCount, 1);
  assert.equal(report.reportItems[0].accountName, 'Legacy SBI Migration');
  assert.equal(report.reportItems[0].previousOpeningBalanceMinorUnits, 2500000);
  assert.equal(report.reportItems[0].previousReportedBalanceMinorUnits, 2500000);
  assert.equal(report.reportItems[0].newCalculatedBalanceMinorUnits, 0);
  assert.equal(report.reportItems[0].deltaMinorUnits, -2500000);

  const backup = await AccountOpeningBalanceBackup.findOne({ accountId: accDoc._id }).lean();
  assert.ok(backup, 'Recoverable backup stored');
  assert.equal(backup.previousOpeningBalanceMinorUnits, 2500000);

  const rawAfter = await Account.collection.findOne({ _id: accDoc._id });
  assert.equal('openingBalanceMinorUnits' in rawAfter, false);
  assert.equal('openingBalanceDate' in rawAfter, false);
});
