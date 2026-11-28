import { randomUUID } from 'node:crypto';
import { Types } from 'mongoose';
import { Account } from '../models/account.model.js';
import { Transaction } from '../models/transaction.model.js';
import { HttpError } from '../utils/http-error.js';
import { appendSyncChange } from '../services/sync-change.service.js';

// ── Helpers ───────────────────────────────────────────────────────────────────

/**
 * Finds the authenticated user's account by _id.
 * Throws 404 when not found or soft-deleted.
 */
async function requireAccount(accountId, userId) {
  if (!Types.ObjectId.isValid(accountId)) {
    throw new HttpError(400, 'INVALID_ACCOUNT_ID', 'Account ID is not valid.');
  }
  const account = await Account.findOne({
    _id      : accountId,
    userId,
    deletedAt: null,
  });
  if (!account) {
    throw new HttpError(404, 'ACCOUNT_NOT_FOUND', 'Account not found.');
  }
  return account;
}

/**
 * Serialises an Account document to a plain object safe for API responses.
 * Strips internal Mongoose fields and normalises types for the Flutter client.
 */
function serialise(doc) {
  const o = doc.toObject ? doc.toObject() : { ...doc };
  return {
    id                     : o._id.toString(),
    clientId               : o.clientId ?? null,
    userId                 : o.userId.toString(),
    accountName            : o.accountName,
    accountType            : o.accountType,
    institutionName        : o.institutionName ?? '',
    accountNumberLastFour  : o.accountNumberLastFour ?? null,
    currency               : o.currency,
    iconCodePoint          : o.iconCodePoint,
    colorValue             : o.colorValue,
    description            : o.description ?? '',
    notes                  : o.notes ?? '',
    isActive               : o.isActive,
    isArchived             : o.isArchived,
    version                : o.version,
    deletedAt              : o.deletedAt ?? null,
    createdAt              : o.createdAt,
    updatedAt              : o.updatedAt,
  };
}

// ── Controller ────────────────────────────────────────────────────────────────

/**
 * POST /api/v1/accounts
 * Create a new account for the authenticated user.
 */
export async function createAccount(req, res) {
  const userId = req.auth.userId;
  const body   = req.validated?.body ?? req.body;

  // If the client supplied a clientId, deduplicate idempotently.
  if (body.clientId) {
    const existing = await Account.findOne({ userId, clientId: body.clientId });
    if (existing) {
      // Return the already-created document — idempotent creation.
      res.status(200).json({ data: serialise(existing) });
      return;
    }
  }

  const account = await Account.create({
    ...body,
    userId,
    clientId       : body.clientId ?? randomUUID(),
    version        : 1,
    lastOperationId: randomUUID(),
  });

  await appendSyncChange({
    userId,
    entityType: 'account',
    document  : account,
  });

  res.status(201).json({ data: serialise(account) });
}

/**
 * GET /api/v1/accounts
 * List all non-deleted accounts for the authenticated user.
 * Archived accounts are included unless ?archived=false is passed.
 */
export async function listAccounts(req, res) {
  const userId   = req.auth.userId;
  const archived = req.query.archived === 'false' ? false : undefined;

  const filter = { userId, deletedAt: null };
  if (archived === false) filter.isArchived = false;

  const accounts = await Account.find(filter).sort({ createdAt: 1 }).lean();
  res.json({ data: accounts.map((a) => serialise({ toObject: () => a, ...a })) });
}

/**
 * GET /api/v1/accounts/:id
 * Fetch a single account by its MongoDB _id.
 */
export async function getAccount(req, res) {
  const account = await requireAccount(req.params.id, req.auth.userId);
  res.json({ data: serialise(account) });
}

/**
 * PUT /api/v1/accounts/:id
 * Full-or-partial update of an account.
 * Increments version and appends a sync-change entry.
 */
export async function updateAccount(req, res) {
  const account = await requireAccount(req.params.id, req.auth.userId);
  const body    = req.validated?.body ?? req.body;

  Object.assign(account, body);
  account.version         = (account.version ?? 1) + 1;
  account.lastOperationId = randomUUID();
  await account.save();

  await appendSyncChange({
    userId    : req.auth.userId,
    entityType: 'account',
    document  : account,
  });

  res.json({ data: serialise(account) });
}

/**
 * DELETE /api/v1/accounts/:id
 *
 * Soft-delete the account.
 * - If the account has linked transactions it is ARCHIVED instead of deleted,
 *   unless the client passes ?force=true (which still soft-deletes only).
 * - Linked transactions are NEVER touched.
 */
export async function deleteAccount(req, res) {
  const account = await requireAccount(req.params.id, req.auth.userId);
  const userId  = req.auth.userId;

  const linkedCount = await Transaction.countDocuments({
    userId,
    accountId: account._id,
    deletedAt: null,
  });

  if (linkedCount > 0 && req.query.force !== 'true') {
    // Archive instead of hard-soft-delete when transactions exist.
    if (!account.isArchived) {
      account.isArchived      = true;
      account.isActive        = false;
      account.version         = (account.version ?? 1) + 1;
      account.lastOperationId = randomUUID();
      await account.save();
      await appendSyncChange({ userId, entityType: 'account', document: account });
    }
    res.status(200).json({
      data   : serialise(account),
      message: `Account has ${linkedCount} linked transaction(s) and has been archived instead of deleted. Pass ?force=true to soft-delete anyway.`,
    });
    return;
  }

  account.deletedAt       = new Date();
  account.isActive        = false;
  account.version         = (account.version ?? 1) + 1;
  account.lastOperationId = randomUUID();
  await account.save();

  await appendSyncChange({
    userId,
    entityType: 'account',
    document  : account,
    operation : 'DELETE',
  });

  res.status(204).end();
}

/**
 * GET /api/v1/accounts/:id/summary
 *
 * Returns the computed balance and transaction statistics for the account.
 *
 * Balance formula (application layer, not DB):
 *   totalIncome + transfersIn - totalExpenses - transfersOut +/- adjustments
 *
 * Every account starts at zero; balances derive strictly from transactions.
 */
export async function getAccountSummary(req, res) {
  const account  = await requireAccount(req.params.id, req.auth.userId);
  const userId   = req.auth.userId;
  const query    = req.validated?.query ?? req.query;
  const from     = query.from ? new Date(query.from) : null;
  const to       = query.to   ? new Date(query.to)   : null;

  const txFilter = {
    userId   : new Types.ObjectId(userId),
    accountId: account._id,
    deletedAt: null,
    ...(from || to
      ? { date: { ...(from ? { $gte: from } : {}), ...(to ? { $lt: to } : {}) } }
      : {}),
  };

  const [incomeAgg, expenseAgg, txCount] = await Promise.all([
    Transaction.aggregate([
      { $match: { ...txFilter, type: 'INCOME'  } },
      { $group: { _id: null, total: { $sum: '$amountMinorUnits' }, count: { $sum: 1 } } },
    ]),
    Transaction.aggregate([
      { $match: { ...txFilter, type: 'EXPENSE' } },
      { $group: { _id: null, total: { $sum: '$amountMinorUnits' }, count: { $sum: 1 } } },
    ]),
    Transaction.countDocuments(txFilter),
  ]);

  const totalIncomeMinorUnits   = incomeAgg[0]?.total  ?? 0;
  const totalExpenseMinorUnits  = expenseAgg[0]?.total ?? 0;
  const incomeCount             = incomeAgg[0]?.count  ?? 0;
  const expenseCount            = expenseAgg[0]?.count ?? 0;

  // Transfers and adjustments are Phase 13 — zero for now, never counted as income/expense.
  const transfersInMinorUnits   = 0;
  const transfersOutMinorUnits  = 0;
  const adjustmentsMinorUnits   = 0;

  const currentBalanceMinorUnits =
    totalIncomeMinorUnits
    + transfersInMinorUnits
    - totalExpenseMinorUnits
    - transfersOutMinorUnits
    + adjustmentsMinorUnits;

  res.json({
    data: {
      accountId                : account._id.toString(),
      accountName              : account.accountName,
      currency                 : account.currency,
      currentBalanceMinorUnits,
      totalIncomeMinorUnits,
      totalExpenseMinorUnits,
      transfersInMinorUnits,
      transfersOutMinorUnits,
      adjustmentsMinorUnits,
      incomeCount,
      expenseCount,
      transactionCount         : txCount,
      from                     : from ?? null,
      to                       : to   ?? null,
    },
  });
}

const escapeRegex = (value) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/**
 * GET /api/v1/accounts/:id/transactions
 *
 * Paginated account-wise transaction history (both INCOME and EXPENSE).
 */
export async function listAccountTransactions(req, res) {
  const account = await requireAccount(req.params.id, req.auth.userId);
  const { page, limit, sort, type, from, to, search } = req.validated.query;

  const filter = {
    userId   : req.auth.userId,
    accountId: account._id,
    deletedAt: null,
  };
  if (type !== 'all') filter.type = type;
  if (from || to) {
    filter.date = {};
    if (from) filter.date.$gte = from;
    if (to)   filter.date.$lt  = to;
  }
  if (search) {
    const safeSearch = new RegExp(escapeRegex(search), 'i');
    filter.$or = [{ name: safeSearch }, { description: safeSearch }, { notes: safeSearch }];
  }

  const sortMap = {
    date_desc  : { date: -1, _id: -1 },
    date_asc   : { date: 1, _id: 1 },
    amount_desc: { amountMinorUnits: -1, _id: -1 },
    amount_asc : { amountMinorUnits: 1, _id: 1 },
  };

  const [items, total] = await Promise.all([
    Transaction.find(filter).sort(sortMap[sort]).skip((page - 1) * limit).limit(limit).lean(),
    Transaction.countDocuments(filter),
  ]);

  res.json({
    data: items,
    pagination: { page, limit, total, pages: Math.ceil(total / limit) },
  });
}
