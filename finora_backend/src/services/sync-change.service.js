import { SyncChange } from '../models/sync-change.model.js';
import { SyncCounter } from '../models/sync-counter.model.js';
import { IncomeCategory } from '../models/income-category.model.js';
import { ExpenseCategory } from '../models/expense-category.model.js';
import { Account } from '../models/account.model.js';

export async function serializeSyncEntity(entityType, document) {
  const data = document.toObject ? document.toObject() : { ...document };
  const serverId = (data._id ?? data.serverId)?.toString();
  delete data._id;
  delete data.__v;

  if (entityType === 'account') {
    // No cross-references needed; return the account fields directly.
    return { ...data, serverId, clientId: data.clientId };
  }

  if (entityType.endsWith('Transaction')) {
    const CategoryModel = entityType === 'incomeTransaction' ? IncomeCategory : ExpenseCategory;
    const [category, account] = await Promise.all([
      CategoryModel.findOne({
        _id: document.categoryId,
        userId: document.userId,
      }).select('clientId defaultKey').lean(),
      document.accountId
        ? Account.findOne({
            _id: document.accountId,
            userId: document.userId,
          }).select('clientId accountName').lean()
        : Promise.resolve(null),
    ]);
    delete data.categoryId;
    data.categoryClientId = category?.clientId ?? null;
    data.categoryDefaultKey = category?.defaultKey ?? null;
    // Phase 12 — expose cross-device accountClientId alongside serverId.
    data.accountServerId = document.accountId ? document.accountId.toString() : null;
    data.accountClientId = account?.clientId ?? null;
    data.accountSnapshotName = data.accountSnapshotName ?? account?.accountName ?? null;
    delete data.accountId;
  }
  return { ...data, serverId, clientId: data.clientId };
}

export async function appendSyncChange({
  userId,
  entityType,
  document,
  operation = 'UPSERT',
  data,
}) {
  if (!document.clientId) {
    const typePrefix = entityType.startsWith('income') ? 'income' : 'expense';
    document.clientId = document.isDefault && document.defaultKey
      ? `${typePrefix}:${document.defaultKey}`
      : `legacy:${document._id}`;
  }
  if (!document.version) document.version = 1;
  if (document.deletedAt === undefined) document.deletedAt = null;
  if (document.isModified('clientId') || document.isModified('version') || document.isModified('deletedAt')) {
    await document.save();
  }
  const counter = await SyncCounter.findOneAndUpdate(
    { userId },
    { $inc: { sequence: 1 }, $setOnInsert: { userId } },
    { upsert: true, returnDocument: 'after', setDefaultsOnInsert: true },
  ).lean();
  const serialized = data ?? await serializeSyncEntity(entityType, document);
  return SyncChange.create({
    userId,
    sequence: counter.sequence,
    entityType,
    clientId: document.clientId,
    serverId: document._id.toString(),
    operation,
    version: document.version ?? 1,
    serverUpdatedAt: document.updatedAt ?? new Date(),
    deletedAt: operation === 'DELETE' ? document.deletedAt ?? new Date() : null,
    data: operation === 'DELETE' ? null : serialized,
  });
}
