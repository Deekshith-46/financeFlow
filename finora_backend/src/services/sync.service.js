import { Types } from 'mongoose';
import { ExpenseCategory } from '../models/expense-category.model.js';
import { IncomeCategory } from '../models/income-category.model.js';
import { Transaction } from '../models/transaction.model.js';
import { Account } from '../models/account.model.js';
import { SyncChange } from '../models/sync-change.model.js';
import { SyncCounter } from '../models/sync-counter.model.js';
import { SyncOperation } from '../models/sync-operation.model.js';
import { HttpError } from '../utils/http-error.js';
import { appendSyncChange, serializeSyncEntity } from './sync-change.service.js';

const entityConfig = {
  incomeCategory  : { model: IncomeCategory, type: 'INCOME'  },
  expenseCategory : { model: ExpenseCategory, type: 'EXPENSE' },
  incomeTransaction : { model: Transaction, type: 'INCOME'  },
  expenseTransaction: { model: Transaction, type: 'EXPENSE' },
  account           : { model: Account },
};

function isCategory(entityType) {
  return entityType.endsWith('Category');
}

function conflictResult(operation, document, entityType) {
  return {
    operationId: operation.operationId,
    entityType,
    clientId: operation.clientId,
    status: 'conflict',
    serverId: document?._id?.toString() ?? null,
    version: document?.version ?? null,
    serverUpdatedAt: document?.updatedAt ?? null,
    serverData: document ? document.toObject?.() ?? document : null,
  };
}

async function findCategoryForTransaction(userId, categoryModel, payload) {
  let category = await categoryModel.findOne({
    userId,
    clientId: payload.categoryClientId,
    deletedAt: null,
  });
  if (!category && payload.categoryDefaultKey) {
    category = await categoryModel.findOne({
      userId,
      defaultKey: payload.categoryDefaultKey,
      deletedAt: null,
    });
  }
  if (!category && payload.categoryId && Types.ObjectId.isValid(payload.categoryId)) {
    category = await categoryModel.findOne({
      _id: payload.categoryId,
      userId,
      deletedAt: null,
    });
  }
  if (!category) {
    throw new HttpError(409, 'CATEGORY_NOT_SYNCED', 'The transaction category has not synchronized yet.');
  }
  return category;
}

async function applyCategoryOperation(userId, operation, config) {
  const CategoryModel = config.model;
  let document = await CategoryModel.findOne({ userId, clientId: operation.clientId });
  const defaultKey = operation.payload.defaultKey?.toString() ?? null;

  if (!document && operation.operation === 'CREATE' && defaultKey) {
    document = await CategoryModel.findOne({ userId, defaultKey, isDefault: true });
    if (document && !document.clientId) {
      document.clientId = operation.clientId;
      document.version = document.version ?? 1;
      await document.save();
    }
  }

  if (operation.operation === 'CREATE') {
    if (document) {
      const data = await serializeSyncEntity(operation.entityType, document);
      return {
        result: {
          operationId: operation.operationId,
          entityType: operation.entityType,
          clientId: operation.clientId,
          status: 'synced',
          serverId: document._id.toString(),
          version: document.version ?? 1,
          serverUpdatedAt: document.updatedAt,
          data,
        },
        document,
        changed: false,
      };
    }
    const name = operation.payload.name?.toString().trim();
    if (!name) throw new HttpError(400, 'INVALID_SYNC_PAYLOAD', 'Category name is required.');
    document = await CategoryModel.create({
      userId,
      clientId: operation.clientId,
      name,
      normalizedName: name.toLowerCase(),
      iconCodePoint: Number(operation.payload.iconCodePoint ?? 0),
      colorValue: Number(operation.payload.colorValue ?? 0),
      isDefault: false,
      defaultKey: null,
      version: 1,
      lastOperationId: operation.operationId,
    });
    return { result: null, document, changed: true };
  }

  if (!document) {
    return {
      result: { ...conflictResult(operation, null, operation.entityType), message: 'Category is missing on the server.' },
      document: null,
      conflict: true,
    };
  }
  if (document.lastOperationId === operation.operationId) {
    return { result: null, document, changed: true };
  }
  if (operation.baseVersion !== (document.version ?? 1)) {
    return { result: conflictResult(operation, document, operation.entityType), document, conflict: true };
  }
  if (operation.operation === 'DELETE') {
    if (document.isDefault) {
      return { result: { ...conflictResult(operation, document, operation.entityType), message: 'Default categories cannot be deleted.' }, document, conflict: true };
    }
    const referenced = await Transaction.exists({
      userId,
      categoryId: document._id,
      deletedAt: null,
    });
    if (referenced) {
      return { result: { ...conflictResult(operation, document, operation.entityType), message: 'Category still contains transactions.' }, document, conflict: true };
    }
    document.deletedAt = new Date();
    document.version = (document.version ?? 1) + 1;
    document.lastOperationId = operation.operationId;
    await document.save();
    return { result: null, document, changed: true, deleted: true };
  }

  const name = operation.payload.name?.toString().trim();
  if (name) {
    document.name = name;
    document.normalizedName = name.toLowerCase();
  }
  if (Number.isInteger(operation.payload.iconCodePoint)) document.iconCodePoint = operation.payload.iconCodePoint;
  if (Number.isInteger(operation.payload.colorValue)) document.colorValue = operation.payload.colorValue;
  document.version = (document.version ?? 1) + 1;
  document.lastOperationId = operation.operationId;
  document.deletedAt = null;
  await document.save();
  return { result: null, document, changed: true };
}

async function findAccountForTransaction(userId, payload, { allowArchived = false, existingAccountId = null } = {}) {
  const accountClientId = payload.accountClientId?.toString();
  const accountRefId = payload.accountServerId?.toString() ?? payload.accountId?.toString();
  if (!accountClientId && !accountRefId) return null;

  let account = null;
  if (accountClientId) {
    account = await Account.findOne({
      userId,
      clientId: accountClientId,
      deletedAt: null,
    });
  }
  if (!account && accountRefId && Types.ObjectId.isValid(accountRefId)) {
    const byId = await Account.findOne({ _id: accountRefId, deletedAt: null });
    if (byId) {
      if (byId.userId.toString() !== userId.toString()) {
        throw new HttpError(403, 'ACCOUNT_FORBIDDEN', 'You do not have permission to use this account.');
      }
      account = byId;
    }
  }
  if (!account) {
    throw new HttpError(409, 'ACCOUNT_NOT_SYNCED', 'The transaction account has not synchronized yet.');
  }
  const sameAccount = existingAccountId && account._id.toString() === existingAccountId.toString();
  if (!allowArchived && !sameAccount && (account.isArchived || !account.isActive)) {
    throw new HttpError(422, 'ACCOUNT_ARCHIVED', 'Archived accounts cannot be used for new transactions.');
  }
  return account;
}

async function applyTransactionOperation(userId, operation, config) {
  const CategoryModel = operation.entityType === 'incomeTransaction' ? IncomeCategory : ExpenseCategory;
  let document = await Transaction.findOne({ userId, clientId: operation.clientId, type: config.type });
  if (operation.operation === 'CREATE' && document) {
    const data = await serializeSyncEntity(operation.entityType, document);
    return {
      result: {
        operationId: operation.operationId,
        entityType: operation.entityType,
        clientId: operation.clientId,
        status: 'synced',
        serverId: document._id.toString(),
        version: document.version ?? 1,
        serverUpdatedAt: document.updatedAt,
        data,
      },
      document,
      changed: false,
    };
  }
  if (!document && operation.operation !== 'CREATE') {
    return { result: conflictResult(operation, null, operation.entityType), document: null, conflict: true };
  }
  if (document?.lastOperationId === operation.operationId) {
    return { result: null, document, changed: true };
  }
  if (operation.operation === 'CREATE') {
    const category = await findCategoryForTransaction(userId, CategoryModel, operation.payload);
    const account = await findAccountForTransaction(userId, operation.payload);
    const amount = Number(operation.payload.amountMinorUnits);
    const date = new Date(operation.payload.date);
    if (!Number.isSafeInteger(amount) || amount <= 0 || Number.isNaN(date.getTime())) {
      throw new HttpError(400, 'INVALID_SYNC_PAYLOAD', 'Transaction amount or date is invalid.');
    }
    const name = operation.payload.name?.toString().trim();
    if (!name) throw new HttpError(400, 'INVALID_SYNC_PAYLOAD', 'Transaction name is required.');
    const currency = (operation.payload.currency?.toString() ?? account?.currency ?? 'INR').toUpperCase();
    if (account && currency !== account.currency.toUpperCase()) {
      throw new HttpError(422, 'CURRENCY_MISMATCH', `Transaction currency (${currency}) does not match account currency (${account.currency}).`);
    }
    document = await Transaction.create({
      userId,
      clientId: operation.clientId,
      type: config.type,
      categoryId: category._id,
      accountId: account ? account._id : null,
      accountSnapshotName: operation.payload.accountSnapshotName?.toString() ?? account?.accountName ?? null,
      name,
      amountMinorUnits: amount,
      currency,
      date,
      description: operation.payload.description?.toString() ?? '',
      notes: operation.payload.notes?.toString() ?? '',
      version: 1,
      lastOperationId: operation.operationId,
    });
    return { result: null, document, changed: true };
  }

  if (operation.baseVersion !== (document.version ?? 1)) {
    return { result: conflictResult(operation, document, operation.entityType), document, conflict: true };
  }
  if (operation.operation === 'DELETE') {
    document.deletedAt = new Date();
    document.version = (document.version ?? 1) + 1;
    document.lastOperationId = operation.operationId;
    await document.save();
    return { result: null, document, changed: true, deleted: true };
  }

  const patch = operation.payload;
  if (patch.categoryClientId || patch.categoryDefaultKey || patch.categoryId) {
    const category = await findCategoryForTransaction(userId, CategoryModel, patch);
    document.categoryId = category._id;
  }
  let effectiveAccount = null;
  const hasAccountPatch =
    Object.prototype.hasOwnProperty.call(patch, 'accountClientId') ||
    Object.prototype.hasOwnProperty.call(patch, 'accountServerId') ||
    Object.prototype.hasOwnProperty.call(patch, 'accountId');
  if (hasAccountPatch) {
    if (patch.accountClientId === null && patch.accountServerId == null && patch.accountId == null) {
      document.accountId = null;
      document.accountSnapshotName = null;
    } else {
      effectiveAccount = await findAccountForTransaction(userId, patch, {
        existingAccountId: document.accountId,
      });
      if (effectiveAccount) {
        document.accountId = effectiveAccount._id;
        document.accountSnapshotName =
          patch.accountSnapshotName?.toString() ?? effectiveAccount.accountName;
      }
    }
  } else if (document.accountId) {
    effectiveAccount = await Account.findOne({ _id: document.accountId, userId, deletedAt: null });
  }
  if (patch.accountSnapshotName !== undefined && !effectiveAccount && patch.accountClientId == null) {
    document.accountSnapshotName = patch.accountSnapshotName?.toString() ?? null;
  }
  if (patch.name != null) document.name = patch.name.toString().trim();
  if (patch.amountMinorUnits != null) {
    const amount = Number(patch.amountMinorUnits);
    if (!Number.isSafeInteger(amount) || amount <= 0) {
      throw new HttpError(400, 'INVALID_SYNC_PAYLOAD', 'Transaction amount is invalid.');
    }
    document.amountMinorUnits = amount;
  }
  const nextCurrency = (patch.currency?.toString() ?? document.currency).toUpperCase();
  if (effectiveAccount && nextCurrency !== effectiveAccount.currency.toUpperCase()) {
    throw new HttpError(422, 'CURRENCY_MISMATCH', `Transaction currency (${nextCurrency}) does not match account currency (${effectiveAccount.currency}).`);
  }
  document.currency = nextCurrency;
  if (patch.date != null) document.date = new Date(patch.date);
  if (patch.description != null) document.description = patch.description.toString();
  if (patch.notes != null) document.notes = patch.notes.toString();
  document.version = (document.version ?? 1) + 1;
  document.lastOperationId = operation.operationId;
  document.deletedAt = null;
  await document.save();
  return { result: null, document, changed: true };
}

// ── Account sync operation ────────────────────────────────────────────────────

async function applyAccountOperation(userId, operation) {
  let document = await Account.findOne({ userId, clientId: operation.clientId });

  // Idempotency: return already-synced record.
  if (operation.operation === 'CREATE' && document) {
    const data = await serializeSyncEntity('account', document);
    return {
      result: {
        operationId   : operation.operationId,
        entityType    : 'account',
        clientId      : operation.clientId,
        status        : 'synced',
        serverId      : document._id.toString(),
        version       : document.version ?? 1,
        serverUpdatedAt: document.updatedAt,
        data,
      },
      document,
      changed: false,
    };
  }

  if (!document && operation.operation !== 'CREATE') {
    return {
      result: {
        operationId: operation.operationId,
        entityType : 'account',
        clientId   : operation.clientId,
        status     : 'conflict',
        serverId   : null,
        version    : null,
        serverUpdatedAt: null,
        serverData : null,
        message    : 'Account not found on server.',
      },
      document: null,
      conflict: true,
    };
  }

  if (document?.lastOperationId === operation.operationId) {
    return { result: null, document, changed: true };
  }

  if (operation.operation === 'CREATE') {
    const p = operation.payload;
    document = await Account.create({
      userId,
      clientId               : operation.clientId,
      accountName            : p.accountName?.toString().trim(),
      accountType            : p.accountType,
      institutionName        : p.institutionName ?? '',
      accountNumberLastFour  : p.accountNumberLastFour ?? null,
      currency               : p.currency ?? 'INR',
      iconCodePoint          : Number(p.iconCodePoint ?? 0xe559),
      colorValue             : Number(p.colorValue ?? 0xff6eade5),
      description            : p.description ?? '',
      notes                  : p.notes ?? '',
      isActive               : true,
      isArchived             : false,
      version                : 1,
      lastOperationId        : operation.operationId,
    });
    return { result: null, document, changed: true };
  }

  // UPDATE or DELETE — version check.
  if (operation.baseVersion !== (document.version ?? 1)) {
    return {
      result: {
        operationId   : operation.operationId,
        entityType    : 'account',
        clientId      : operation.clientId,
        status        : 'conflict',
        serverId      : document._id.toString(),
        version       : document.version,
        serverUpdatedAt: document.updatedAt,
        serverData    : document.toObject(),
      },
      document,
      conflict: true,
    };
  }

  if (operation.operation === 'DELETE') {
    document.deletedAt       = new Date();
    document.isActive        = false;
    document.version         = (document.version ?? 1) + 1;
    document.lastOperationId = operation.operationId;
    await document.save();
    return { result: null, document, changed: true, deleted: true };
  }

  // UPDATE
  const p = operation.payload;
  if (p.accountName       != null) document.accountName       = p.accountName.toString().trim();
  if (p.accountType       != null) document.accountType       = p.accountType;
  if (p.institutionName   != null) document.institutionName   = p.institutionName.toString();
  if (p.accountNumberLastFour !== undefined) document.accountNumberLastFour = p.accountNumberLastFour;
  if (p.currency          != null) document.currency          = p.currency.toString();
  if (p.iconCodePoint     != null) document.iconCodePoint     = Number(p.iconCodePoint);
  if (p.colorValue        != null) document.colorValue        = Number(p.colorValue);
  if (p.description       != null) document.description       = p.description.toString();
  if (p.notes             != null) document.notes             = p.notes.toString();
  if (p.isArchived        != null) document.isArchived        = Boolean(p.isArchived);
  if (p.isActive          != null) document.isActive          = Boolean(p.isActive);
  document.version         = (document.version ?? 1) + 1;
  document.lastOperationId = operation.operationId;
  document.deletedAt       = null;
  await document.save();
  return { result: null, document, changed: true };
}

// ─────────────────────────────────────────────────────────────────────────────

async function saveReceipt(userId, operationId, result) {
  try {
    await SyncOperation.create({ userId, operationId, result });
    return result;
  } catch (error) {
    if (error?.code !== 11000) throw error;
    const existing = await SyncOperation.findOne({ userId, operationId }).lean();
    return existing?.result ?? result;
  }
}

export async function pushOperations(userId, operations) {
  const results = [];
  for (const operation of operations) {
    const receipt = await SyncOperation.findOne({ userId, operationId: operation.operationId }).lean();
    if (receipt) {
      results.push(receipt.result);
      continue;
    }
    const config = entityConfig[operation.entityType];
    if (!config) {
      results.push({ operationId: operation.operationId, status: 'failed', message: 'Unsupported entity type.' });
      continue;
    }
    try {
      const applied = operation.entityType === 'account'
        ? await applyAccountOperation(userId, operation)
        : isCategory(operation.entityType)
          ? await applyCategoryOperation(userId, operation, config)
          : await applyTransactionOperation(userId, operation, config);
      let result = applied.result;
      if (!applied.conflict && applied.changed) {
        await appendSyncChange({
          userId,
          entityType: operation.entityType,
          document: applied.document,
          operation: applied.deleted ? 'DELETE' : 'UPSERT',
        });
        const data = await serializeSyncEntity(operation.entityType, applied.document);
        result = {
          operationId: operation.operationId,
          entityType: operation.entityType,
          clientId: operation.clientId,
          status: 'synced',
          serverId: applied.document._id.toString(),
          version: applied.document.version ?? 1,
          serverUpdatedAt: applied.document.updatedAt,
          data,
        };
      }
      if (applied.conflict) {
        result = { ...result, status: 'conflict' };
      }
      results.push(await saveReceipt(userId, operation.operationId, result));
    } catch (error) {
      if (error?.code === 11000) {
        const existing = await config.model.findOne({ userId, clientId: operation.clientId });
        if (existing) {
          const data = await serializeSyncEntity(operation.entityType, existing);
          const result = {
            operationId: operation.operationId,
            entityType: operation.entityType,
            clientId: operation.clientId,
            status: 'synced',
            serverId: existing._id.toString(),
            version: existing.version ?? 1,
            serverUpdatedAt: existing.updatedAt,
            data,
          };
          results.push(await saveReceipt(userId, operation.operationId, result));
          continue;
        }
      }
      results.push({
        operationId: operation.operationId,
        entityType: operation.entityType,
        clientId: operation.clientId,
        status: 'failed',
        code: error.code ?? 'SYNC_FAILED',
        message: error.status ? error.message : 'Sync operation failed; retry later.',
      });
    }
  }
  return { results };
}

async function backfillLegacyRecords(userId) {
  const configs = [
    { model: IncomeCategory, type: 'incomeCategory', prefix: 'income' },
    { model: ExpenseCategory, type: 'expenseCategory', prefix: 'expense' },
    { model: Transaction, type: 'incomeTransaction', transactionType: 'INCOME' },
    { model: Transaction, type: 'expenseTransaction', transactionType: 'EXPENSE' },
    { model: Account, type: 'account', prefix: 'account' },
  ];
  for (const config of configs) {
    const filter = { userId, clientId: null };
    if (config.transactionType) filter.type = config.transactionType;
    const records = await config.model.find(filter);
    for (const document of records) {
      const clientId = config.transactionType
        ? `legacy:${document._id}`
        : config.type === 'account'
          ? `account:${document._id}`
          : document.isDefault && document.defaultKey
            ? `${config.prefix}:${document.defaultKey}`
            : `legacy:${document._id}`;
      document.clientId = clientId;
      document.version = document.version ?? 1;
      document.deletedAt = document.deletedAt ?? null;
      await document.save();
      await appendSyncChange({
        userId,
        entityType: config.type,
        document,
        operation: document.deletedAt ? 'DELETE' : 'UPSERT',
      });
    }
  }
}

export async function pullChanges(userId, cursor = 0, limit = 200) {
  await backfillLegacyRecords(userId);
  const changes = await SyncChange.find({ userId, sequence: { $gt: cursor } })
    .sort({ sequence: 1 })
    .limit(limit + 1)
    .lean();
  const contiguous = [];
  let expected = cursor + 1;
  for (const change of changes) {
    if (change.sequence !== expected) break;
    contiguous.push(change);
    expected += 1;
    if (contiguous.length === limit) break;
  }
  const nextCursor = contiguous.length ? contiguous.at(-1).sequence : cursor;
  return {
    changes: contiguous.map((change) => ({
      sequence: change.sequence,
      entityType: change.entityType,
      clientId: change.clientId,
      serverId: change.serverId,
      operation: change.operation,
      version: change.version,
      serverUpdatedAt: change.serverUpdatedAt,
      deletedAt: change.deletedAt,
      data: change.data,
    })),
    nextCursor,
    hasMore: contiguous.length === limit,
  };
}

export async function status(userId) {
  const [counter, operations, incomeCategories, expenseCategories, totals, accountCount] =
    await Promise.all([
      SyncCounter.findOne({ userId }).lean(),
      SyncOperation.countDocuments({ userId }),
      IncomeCategory.countDocuments({ userId, deletedAt: null }),
      ExpenseCategory.countDocuments({ userId, deletedAt: null }),
      Transaction.aggregate([
        { $match: { userId: new Types.ObjectId(userId), deletedAt: null } },
        {
          $group: {
            _id: '$type',
            count: { $sum: 1 },
            totalMinorUnits: { $sum: '$amountMinorUnits' },
          },
        },
      ]),
      Account.countDocuments({ userId, deletedAt: null }),
    ]);
  const byType = new Map(totals.map((entry) => [entry._id, entry]));
  return {
    latestCursor: counter?.sequence ?? 0,
    processedOperations: operations,
    recordCounts: {
      incomeCategories,
      expenseCategories,
      incomeTransactions : byType.get('INCOME')?.count  ?? 0,
      expenseTransactions: byType.get('EXPENSE')?.count ?? 0,
      incomeMinorUnits   : byType.get('INCOME')?.totalMinorUnits  ?? 0,
      expenseMinorUnits  : byType.get('EXPENSE')?.totalMinorUnits ?? 0,
      accounts           : accountCount,
    },
  };
}
