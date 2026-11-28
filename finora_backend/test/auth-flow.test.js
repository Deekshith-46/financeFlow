import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { MongoMemoryServer } from 'mongodb-memory-server';
import { createApp } from '../src/app.js';
import { connectDatabase, disconnectDatabase } from '../src/config/database.js';

let mongoServer;
let agent;

test.before(async () => {
  mongoServer = await MongoMemoryServer.create({
    replSet: { count: 1 },
  });
  const uri = mongoServer.getUri('finora_test');
  process.env.MONGODB_URI = uri;
  await connectDatabase(uri);
  agent = request.agent(createApp());
});

test.after(async () => {
  await disconnectDatabase();
  await mongoServer.stop();
});

test('Flutter Web localhost origin passes the CORS JSON/auth preflight', async () => {
  const response = await agent
    .options('/api/v1/auth/register')
    .set('Origin', 'http://localhost:58919')
    .set('Access-Control-Request-Method', 'POST')
    .set('Access-Control-Request-Headers', 'authorization,content-type')
    .expect(204);

  assert.equal(
    response.headers['access-control-allow-origin'],
    'http://localhost:58919',
  );
  assert.match(response.headers['access-control-allow-methods'], /POST/);
  assert.match(response.headers['access-control-allow-headers'], /authorization/i);
});

test('register -> login -> profile -> refresh -> create transaction is user-scoped', async () => {
  const first = {
    username: 'alice_finora',
    email: 'alice@example.test',
    password: 'StrongPass123',
    displayName: 'Alice Finch',
  };

  const second = {
    username: 'bob_finora',
    email: 'bob@example.test',
    password: 'StrongPass123',
    displayName: 'Bob Finch',
  };

  const registerResponse = await agent
    .post('/api/v1/auth/register')
    .send(first)
    .expect(201);

  const accessToken = registerResponse.body.data.accessToken;
  const refreshToken = registerResponse.body.data.refreshToken;

  assert.ok(accessToken);
  assert.ok(refreshToken);

  const meResponse = await agent
    .get('/api/v1/auth/me')
    .set('Authorization', `Bearer ${accessToken}`)
    .expect(200);

  assert.equal(meResponse.body.data.username, 'alice_finora');
  assert.ok(meResponse.body.data.settings);
  assert.equal(meResponse.body.data.settings.userId.toString(), meResponse.body.data.id);

  const loginResponse = await agent
    .post('/api/v1/auth/login')
    .send({ identifier: first.username, password: first.password })
    .expect(200);

  assert.ok(loginResponse.body.data.accessToken);

  const refreshResponse = await agent
    .post('/api/v1/auth/refresh')
    .send({ refreshToken })
    .expect(200);

  assert.ok(refreshResponse.body.data.accessToken);

  const secondRegister = await agent
    .post('/api/v1/auth/register')
    .send(second)
    .expect(201);

  const secondToken = secondRegister.body.data.accessToken;
  const categoryResponse = await agent
    .post('/api/v1/income/categories')
    .set('Authorization', `Bearer ${secondToken}`)
    .send({ name: 'Consulting', iconCodePoint: 0xe8f9, colorValue: 123456 })
    .expect(201);

  const categoryId = categoryResponse.body.data._id;
  const txResponse = await agent
    .post('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${secondToken}`)
    .send({
      categoryId,
      name: 'Client payment',
      amountMinorUnits: 125000,
      date: '2026-11-10T00:00:00.000Z',
      description: 'Project milestone',
      notes: 'User B only',
    })
    .expect(201);

  assert.equal(txResponse.body.data.userId, secondRegister.body.data.user.id);

  const otherUserPayload = await agent
    .get('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${accessToken}`)
    .query({ page: 1, limit: 10 })
    .expect(200);

  assert.equal(otherUserPayload.body.data.length, 0);

  const userBIncome = await agent
    .get('/api/v1/income/transactions')
    .set('Authorization', `Bearer ${secondToken}`)
    .query({ page: 1, limit: 10 })
    .expect(200);

  assert.equal(userBIncome.body.data.length, 1);
  assert.equal(userBIncome.body.data[0].name, 'Client payment');
});

test('sync push is idempotent and reports stale updates as conflicts', async () => {
  const registered = await agent
    .post('/api/v1/auth/register')
    .send({
      username: 'sync_user',
      email: 'sync@example.test',
      password: 'StrongPass123',
    })
    .expect(201);
  const token = registered.body.data.accessToken;
  const clientId = randomUUID();
  const categoryOperation = {
    operationId: randomUUID(),
    entityType: 'incomeCategory',
    clientId,
    operation: 'CREATE',
    baseVersion: 0,
    payload: {
      name: 'Cloud Consulting',
      iconCodePoint: 59640,
      colorValue: 4294967295,
    },
  };

  const pushed = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [categoryOperation] })
    .expect(200);
  const result = pushed.body.data.results[0];
  assert.equal(result.status, 'synced');
  assert.equal(result.clientId, clientId);
  assert.equal(result.version, 1);

  const repeated = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [categoryOperation] })
    .expect(200);
  assert.equal(repeated.body.data.results[0].serverId, result.serverId);

  const transactionClientId = randomUUID();
  const transactionCreate = {
    operationId: randomUUID(),
    entityType: 'incomeTransaction',
    clientId: transactionClientId,
    operation: 'CREATE',
    baseVersion: 0,
    payload: {
      categoryClientId: clientId,
      name: 'Offline invoice',
      amountMinorUnits: 450000,
      currency: 'INR',
      date: '2026-11-12T00:00:00.000Z',
      description: 'Created offline',
      notes: '',
    },
  };
  const transactionPush = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [transactionCreate] })
    .expect(200);
  assert.equal(transactionPush.body.data.results[0].status, 'synced');
  assert.equal(transactionPush.body.data.results[0].version, 1);

  const transactionRetry = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [transactionCreate] })
    .expect(200);
  assert.equal(
    transactionRetry.body.data.results[0].serverId,
    transactionPush.body.data.results[0].serverId,
  );

  const updateOperation = {
    operationId: randomUUID(),
    entityType: 'incomeCategory',
    clientId,
    operation: 'UPDATE',
    baseVersion: 1,
    payload: { name: 'Cloud Consulting Updated' },
  };
  const updateResponse = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [updateOperation] })
    .expect(200);
  assert.equal(updateResponse.body.data.results[0].version, 2);

  const staleOperation = {
    ...updateOperation,
    operationId: randomUUID(),
    payload: { name: 'Stale edit from other device' },
  };
  const conflict = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [staleOperation] })
    .expect(200);
  assert.equal(conflict.body.data.results[0].status, 'conflict');
  assert.equal(conflict.body.data.results[0].version, 2);

  const pull = await agent
    .get('/api/v1/sync/pull')
    .set('Authorization', `Bearer ${token}`)
    .query({ cursor: 0, limit: 20 })
    .expect(200);
  assert.ok(pull.body.data.changes.length >= 2);
  assert.ok(pull.body.data.nextCursor >= 2);
  const pulledTransaction = pull.body.data.changes.find(
    (change) => change.clientId === transactionClientId,
  );
  assert.equal(pulledTransaction.data.categoryClientId, clientId);

  const transactionDelete = {
    operationId: randomUUID(),
    entityType: 'incomeTransaction',
    clientId: transactionClientId,
    operation: 'DELETE',
    baseVersion: 1,
    payload: {},
  };
  const deleted = await agent
    .post('/api/v1/sync/push')
    .set('Authorization', `Bearer ${token}`)
    .send({ operations: [transactionDelete] })
    .expect(200);
  assert.equal(deleted.body.data.results[0].status, 'synced');
  assert.equal(deleted.body.data.results[0].version, 2);

  const otherUser = await agent
    .post('/api/v1/auth/register')
    .send({
      username: 'sync_other_user',
      email: 'sync-other@example.test',
      password: 'StrongPass123',
    })
    .expect(201);
  const otherPull = await agent
    .get('/api/v1/sync/pull')
    .set('Authorization', `Bearer ${otherUser.body.data.accessToken}`)
    .query({ cursor: 0 })
    .expect(200);
  assert.equal(otherPull.body.data.changes.length, 0);
});

test('PATCH /auth/me edits displayName, username, base64 profile photo, rejects taken username, and POST /auth/change-password rotates session', async () => {
  const regA = await agent
    .post('/api/v1/auth/register')
    .send({
      username: 'edit_alice',
      email: 'edit-alice@example.test',
      password: 'StrongPass123',
      displayName: 'Alice Original',
    })
    .expect(201);
  const tokenA = regA.body.data.accessToken;

  await agent
    .post('/api/v1/auth/register')
    .send({
      username: 'edit_bob',
      email: 'edit-bob@example.test',
      password: 'StrongPass123',
      displayName: 'Bob Original',
    })
    .expect(201);

  // Taking another user's username returns 409
  const dupRes = await agent
    .patch('/api/v1/auth/me')
    .set('Authorization', `Bearer ${tokenA}`)
    .send({ username: 'edit_bob' })
    .expect(409);
  assert.equal(dupRes.body.error.code, 'USERNAME_TAKEN');

  // Updating name, username, and data-URI profile photo saves cleanly and includes settings
  const sampleDataUri = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
  const patchRes = await agent
    .patch('/api/v1/auth/me')
    .set('Authorization', `Bearer ${tokenA}`)
    .send({
      username: 'edit_alice_new',
      displayName: 'Alice Updated',
      profileImageUrl: sampleDataUri,
    })
    .expect(200);
  assert.equal(patchRes.body.data.username, 'edit_alice_new');
  assert.equal(patchRes.body.data.displayName, 'Alice Updated');
  assert.equal(patchRes.body.data.profileImageUrl, sampleDataUri);
  assert.ok(patchRes.body.data.settings);

  // Wrong current password rejected
  await agent
    .post('/api/v1/auth/change-password')
    .set('Authorization', `Bearer ${tokenA}`)
    .send({
      currentPassword: 'WrongPassword1',
      newPassword: 'UpdatedPass123',
    })
    .expect(401);

  // Valid password change succeeds and returns new tokens + preserved settings
  const cpRes = await agent
    .post('/api/v1/auth/change-password')
    .set('Authorization', `Bearer ${tokenA}`)
    .send({
      currentPassword: 'StrongPass123',
      newPassword: 'UpdatedPass123',
    })
    .expect(200);
  assert.ok(cpRes.body.data.accessToken);
  assert.ok(cpRes.body.data.user.settings);

  // Old password rejected on login; new password succeeds
  await agent
    .post('/api/v1/auth/login')
    .send({ identifier: 'edit_alice_new', password: 'StrongPass123' })
    .expect(401);

  await agent
    .post('/api/v1/auth/login')
    .send({ identifier: 'edit_alice_new', password: 'UpdatedPass123' })
    .expect(200);
});
