/**
 * Phase 12 Integration Tests — Account-wise Income & Expense Integration
 *
 * Run via: npm test (or node --test --require ./test/env-setup.js test/phase12.test.js)
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { MongoMemoryServer } from 'mongodb-memory-server';
import { createApp } from '../src/app.js';
import { connectDatabase, disconnectDatabase } from '../src/config/database.js';

let mongoServer;
let agent;

const alice = {
  username: `alice_p12_${Date.now()}`,
  email: `alice_p12_${Date.now()}@example.test`,
  password: 'StrongPass123',
  displayName: 'Alice Phase12',
};

const bob = {
  username: `bob_p12_${Date.now()}`,
  email: `bob_p12_${Date.now()}@example.test`,
  password: 'StrongPass123',
  displayName: 'Bob Phase12',
};

let aliceToken;
let bobToken;
let aliceIncomeCatId;
let aliceExpenseCatId;
let aliceInrAccountId;
let aliceUsdAccountId;
let aliceSecondaryInrId;
let bobInrAccountId;

test.before(async () => {
  mongoServer = await MongoMemoryServer.create({ replSet: { count: 1 } });
  const uri = mongoServer.getUri('finora_phase12_test');
  process.env.MONGODB_URI = uri;
  await connectDatabase(uri);
  agent = request.agent(createApp());

  const [aReg, bReg] = await Promise.all([
    agent.post('/api/v1/auth/register').send(alice).expect(201),
    agent.post('/api/v1/auth/register').send(bob).expect(201),
  ]);
  aliceToken = aReg.body.data.accessToken;
  bobToken = bReg.body.data.accessToken;

  const [incCat, expCat] = await Promise.all([
    agent
      .post('/api/v1/income/categories')
      .set('Authorization', `Bearer ${aliceToken}`)
      .send({ name: 'Consulting P12', iconCodePoint: 0xe8f9, colorValue: 0xff43b78b })
      .expect(201),
    agent
      .post('/api/v1/expense/categories')
      .set('Authorization', `Bearer ${aliceToken}`)
      .send({ name: 'Market P12', iconCodePoint: 0xe59c, colorValue: 0xffeb7895 })
      .expect(201),
  ]);
  aliceIncomeCatId = incCat.body.data._id;
  aliceExpenseCatId = expCat.body.data._id;

  const [a1, a2, a3, b1] = await Promise.all([
    agent
      .post('/api/v1/accounts')
      .set('Authorization', `Bearer ${aliceToken}`)
      .send({
        accountName: 'HDFC Savings',
        accountType: 'SAVINGS',
        currency: 'INR',
      })
      .expect(201),
    agent
      .post('/api/v1/accounts')
      .set('Authorization', `Bearer ${aliceToken}`)
      .send({
        accountName: 'Cash Wallet',
        accountType: 'CASH_WALLET',
        currency: 'INR',
      })
      .expect(201),
    agent
      .post('/api/v1/accounts')
      .set('Authorization', `Bearer ${aliceToken}`)
      .send({
        accountName: 'USD Travel',
        accountType: 'DIGITAL_WALLET',
        currency: 'USD',
      })
      .expect(201),
    agent
      .post('/api/v1/accounts')
      .set('Authorization', `Bearer ${bobToken}`)
      .send({
        accountName: 'Bob Bank',
        accountType: 'CURRENT',
        currency: 'INR',
      })
      .expect(201),
  ]);

  aliceInrAccountId = a1.body.data.id;
  aliceSecondaryInrId = a2.body.data.id;
  aliceUsdAccountId = a3.body.data.id;
  bobInrAccountId = b1.body.data.id;
});

test.after(async () => {
  await disconnectDatabase();
  await mongoServer.stop();
});

test('1. create income & expense with accountId updates account balance summary accurately', async () => {
  const incRes = await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceIncomeCatId,
      accountId: aliceInrAccountId,
      name: 'November Salary',
      amountMinorUnits: 500000,
      currency: 'INR',
      date: '2026-11-05T00:00:00.000Z',
    })
    .expect(201);
  assert.equal(incRes.body.data.accountId, aliceInrAccountId);
  assert.equal(incRes.body.data.accountSnapshotName, 'HDFC Savings');

  const expRes = await agent
    .post('/api/v1/expense/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceExpenseCatId,
      accountId: aliceInrAccountId,
      name: 'Weekly Market',
      amountMinorUnits: 120050,
      currency: 'INR',
      date: '2026-11-06T00:00:00.000Z',
    })
    .expect(201);
  assert.equal(expRes.body.data.accountId, aliceInrAccountId);

  const summaryRes = await agent
    .get(`/api/v1/accounts/${aliceInrAccountId}/summary`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  const s = summaryRes.body.data;
  assert.equal(s.openingBalanceMinorUnits, undefined);
  assert.equal(s.totalIncomeMinorUnits, 500000);
  assert.equal(s.totalExpenseMinorUnits, 120050);
  assert.equal(s.currentBalanceMinorUnits, 500000 - 120050);
  assert.equal(s.adjustmentsMinorUnits, 0);
});

test('2. cross-user account ownership is rejected (403) on create, update, and list', async () => {
  const createRes = await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceIncomeCatId,
      accountId: bobInrAccountId,
      name: 'Cross user attempt',
      amountMinorUnits: 1000,
      currency: 'INR',
      date: '2026-11-07T00:00:00.000Z',
    })
    .expect(403);
  assert.equal(createRes.body.error.code, 'ACCOUNT_FORBIDDEN');

  // Create valid transaction, then try patching accountId to Bob's account
  const validTx = await agent
    .post('/api/v1/expense/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceExpenseCatId,
      accountId: aliceSecondaryInrId,
      name: 'Coffee',
      amountMinorUnits: 15000,
      currency: 'INR',
      date: '2026-11-07T00:00:00.000Z',
    })
    .expect(201);

  const patchRes = await agent
    .patch(`/api/v1/expense/transactions/${validTx.body.data._id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({ accountId: bobInrAccountId })
    .expect(403);
  assert.equal(patchRes.body.error.code, 'ACCOUNT_FORBIDDEN');

  await agent
    .get('/api/v1/expense/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ accountId: bobInrAccountId })
    .expect(403);
});

test('3. currency mismatch between transaction and account returns 422', async () => {
  const res = await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceIncomeCatId,
      accountId: aliceUsdAccountId,
      name: 'INR into USD',
      amountMinorUnits: 5000,
      currency: 'INR',
      date: '2026-11-08T00:00:00.000Z',
    })
    .expect(422);
  assert.equal(res.body.error.code, 'CURRENCY_MISMATCH');
});

test('4. edit account association and delete transaction update both account balances', async () => {
  const txRes = await agent
    .post('/api/v1/expense/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceExpenseCatId,
      accountId: aliceInrAccountId,
      name: 'Switchable Expense',
      amountMinorUnits: 20000,
      currency: 'INR',
      date: '2026-11-09T00:00:00.000Z',
    })
    .expect(201);
  const txId = txRes.body.data._id;

  // Move expense from HDFC Savings to Cash Wallet
  const updated = await agent
    .patch(`/api/v1/expense/transactions/${txId}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({ accountId: aliceSecondaryInrId })
    .expect(200);
  assert.equal(updated.body.data.accountId, aliceSecondaryInrId);
  assert.equal(updated.body.data.accountSnapshotName, 'Cash Wallet');

  const hdfcSummary = await agent
    .get(`/api/v1/accounts/${aliceInrAccountId}/summary`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  assert.equal(hdfcSummary.body.data.totalExpenseMinorUnits, 120050);

  const cashSummaryBeforeDelete = await agent
    .get(`/api/v1/accounts/${aliceSecondaryInrId}/summary`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  assert.equal(cashSummaryBeforeDelete.body.data.totalExpenseMinorUnits, 35000); // 15000 + 20000

  await agent
    .delete(`/api/v1/expense/transactions/${txId}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(204);

  const cashSummaryAfterDelete = await agent
    .get(`/api/v1/accounts/${aliceSecondaryInrId}/summary`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  assert.equal(cashSummaryAfterDelete.body.data.totalExpenseMinorUnits, 15000);
});

test('5. archived account blocks new transactions, preserves history & allows non-account edits', async () => {
  const archAccRes = await agent
    .post('/api/v1/accounts')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      accountName: 'Old Bank',
      accountType: 'SAVINGS',
      currency: 'INR',
    })
    .expect(201);
  const archId = archAccRes.body.data.id;

  const existingTx = await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceIncomeCatId,
      accountId: archId,
      name: 'Pre-archive bonus',
      amountMinorUnits: 5000,
      currency: 'INR',
      date: '2026-11-01T00:00:00.000Z',
    })
    .expect(201);

  // Deleting account with linked transactions archives it instead of deleting
  const delAccRes = await agent
    .delete(`/api/v1/accounts/${archId}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  assert.equal(delAccRes.body.data.isArchived, true);

  // New transaction against archived account is rejected
  await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceIncomeCatId,
      accountId: archId,
      name: 'Should fail',
      amountMinorUnits: 1000,
      currency: 'INR',
      date: '2026-11-10T00:00:00.000Z',
    })
    .expect(422);

  // Editing non-account fields on existing transaction linked to archived account still succeeds
  const editExisting = await agent
    .patch(`/api/v1/income/transactions/${existingTx.body.data._id}`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({ name: 'Pre-archive bonus (edited)', amountMinorUnits: 6000 })
    .expect(200);
  assert.equal(editExisting.body.data.name, 'Pre-archive bonus (edited)');
  assert.equal(editExisting.body.data.accountId, archId);

  // Historical summary on archived account remains accessible
  const archSummary = await agent
    .get(`/api/v1/accounts/${archId}/summary`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  assert.equal(archSummary.body.data.currentBalanceMinorUnits, 6000);
});

test('6. legacy unassigned transactions, account filter, paginated account history, and dashboard summary', async () => {
  // Legacy unassigned transaction (accountId: null)
  await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      categoryId: aliceIncomeCatId,
      accountId: null,
      name: 'Legacy Gift',
      amountMinorUnits: 30000,
      currency: 'INR',
      date: '2026-10-15T00:00:00.000Z',
    })
    .expect(201);

  const unassignedList = await agent
    .get('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ accountId: 'unassigned' })
    .expect(200);
  assert.equal(unassignedList.body.data.length, 1);
  assert.equal(unassignedList.body.data[0].name, 'Legacy Gift');

  const hdfcIncList = await agent
    .get('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ accountId: aliceInrAccountId })
    .expect(200);
  assert.equal(hdfcIncList.body.data.length, 1);
  assert.equal(hdfcIncList.body.data[0].name, 'November Salary');

  const acctHistory = await agent
    .get(`/api/v1/accounts/${aliceInrAccountId}/transactions`)
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ page: 1, limit: 1, sort: 'date_desc' })
    .expect(200);
  assert.equal(acctHistory.body.data.length, 1);
  assert.equal(acctHistory.body.pagination.total, 2);
  assert.equal(acctHistory.body.pagination.pages, 2);

  const dashRes = await agent
    .get('/api/v1/analytics/dashboard')
    .set('Authorization', `Bearer ${aliceToken}`)
    .expect(200);
  const d = dashRes.body.data;
  // Archived account 'Old Bank' must NOT be included in combinedBalanceByCurrency
  const expectedInrCombined = (500000 - 120050) + (0 - 15000);
  assert.equal(d.combinedBalanceByCurrency.INR, expectedInrCombined);
  assert.equal(d.combinedBalanceByCurrency.USD, 0);
  assert.ok(Array.isArray(d.accountsSummary));
  // Legacy transaction still counts in overall lifetime income!
  assert.equal(d.lifetime.incomeMinorUnits, 500000 + 6000 + 30000);
});

test('7. sync push resolves accountClientId, rejects unsynced account (409) & cross-user account (403), and sync pull returns accountClientId', async () => {
  const accClientId = randomUUID();
  const txClientId = randomUUID();
  const catClientId = randomUUID();

  await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [
        {
          operationId: randomUUID(),
          clientId: catClientId,
          entityType: 'incomeCategory',
          operation: 'CREATE',
          baseVersion: 0,
          payload: { name: 'Sync Bonus', iconCodePoint: 0xe8f9, colorValue: 0xff43b78b },
        },
      ],
    })
    .expect(200);

  // Pushing transaction before account exists returns 409 ACCOUNT_NOT_SYNCED (not discarded)
  const prematurePush = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [
        {
          operationId: randomUUID(),
          clientId: txClientId,
          entityType: 'incomeTransaction',
          operation: 'CREATE',
          baseVersion: 0,
          payload: {
            categoryClientId: catClientId,
            accountClientId: accClientId,
            accountSnapshotName: 'Offline Account',
            name: 'Offline Payout',
            amountMinorUnits: 75000,
            currency: 'INR',
            date: '2026-11-15T00:00:00.000Z',
          },
        },
      ],
    })
    .expect(200);
  assert.equal(prematurePush.body.data.results[0].status, 'failed');
  assert.equal(prematurePush.body.data.results[0].code, 'ACCOUNT_NOT_SYNCED');

  // Now push the account, then push the transaction
  const syncBoth = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [
        {
          operationId: randomUUID(),
          clientId: accClientId,
          entityType: 'account',
          operation: 'CREATE',
          baseVersion: 0,
          payload: {
            accountName: 'Offline Account',
            accountType: 'SAVINGS',
            currency: 'INR',
          },
        },
        {
          operationId: randomUUID(),
          clientId: txClientId,
          entityType: 'incomeTransaction',
          operation: 'CREATE',
          baseVersion: 0,
          payload: {
            categoryClientId: catClientId,
            accountClientId: accClientId,
            accountSnapshotName: 'Offline Account',
            name: 'Offline Payout',
            amountMinorUnits: 75000,
            currency: 'INR',
            date: '2026-11-15T00:00:00.000Z',
          },
        },
      ],
    })
    .expect(200);
  assert.equal(syncBoth.body.data.results[0].status, 'synced');
  assert.equal(syncBoth.body.data.results[1].status, 'synced');
  assert.equal(syncBoth.body.data.results[1].data.accountClientId, accClientId);

  // Pull includes accountClientId on the transaction change
  const pull = await agent
    .get('/api/v1/sync/pull')
    .set('Authorization', `Bearer ${aliceToken}`)
    .query({ cursor: 0, limit: 200 })
    .expect(200);
  const pulledTx = pull.body.data.changes.find((c) => c.clientId === txClientId);
  assert.ok(pulledTx);
  assert.equal(pulledTx.data.accountClientId, accClientId);

  // Cross-user accountServerId via sync is rejected with 403
  const crossUserPush = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${aliceToken}`)
    .send({
      operations: [
        {
          operationId: randomUUID(),
          clientId: randomUUID(),
          entityType: 'incomeTransaction',
          operation: 'CREATE',
          baseVersion: 0,
          payload: {
            categoryClientId: catClientId,
            accountServerId: bobInrAccountId,
            name: 'Cross User Sync',
            amountMinorUnits: 1000,
            currency: 'INR',
            date: '2026-11-15T00:00:00.000Z',
          },
        },
      ],
    })
    .expect(200);
  assert.equal(crossUserPush.body.data.results[0].status, 'failed');
  assert.equal(crossUserPush.body.data.results[0].code, 'ACCOUNT_FORBIDDEN');
});
