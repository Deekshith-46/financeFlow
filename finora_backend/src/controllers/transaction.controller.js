import { randomUUID } from 'node:crypto';
import { Types } from 'mongoose';
import { ExpenseCategory } from '../models/expense-category.model.js';
import { IncomeCategory } from '../models/income-category.model.js';
import { Transaction } from '../models/transaction.model.js';
import { Account } from '../models/account.model.js';
import { UserSettings } from '../models/user-settings.model.js';
import { HttpError } from '../utils/http-error.js';
import { appendSyncChange } from '../services/sync-change.service.js';

const escapeRegex = (value) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/**
 * Phase 12 — resolve and validate account ownership.
 *
 * Returns the account document when accountId is provided; returns null for
 * legacy/unassigned transactions. Throws 403 when the account belongs to a
 * different user, and 404 when the account does not exist or is deleted.
 * Throws 422 when the account is archived (cannot receive new transactions).
 */
async function resolveAccount(userId, accountId, { allowArchived = false } = {}) {
  if (!accountId) return null;
  if (!Types.ObjectId.isValid(accountId)) {
    throw new HttpError(400, 'INVALID_ACCOUNT_ID', 'Account ID is not valid.');
  }
  const account = await Account.findOne({ _id: accountId, deletedAt: null }).lean();
  if (!account) {
    throw new HttpError(404, 'ACCOUNT_NOT_FOUND', 'Account not found.');
  }
  // Ownership — never trust the userId from the request body.
  if (account.userId.toString() !== userId.toString()) {
    throw new HttpError(403, 'ACCOUNT_FORBIDDEN',
      'You do not have permission to use this account.');
  }
  if (!allowArchived && (account.isArchived || !account.isActive)) {
    throw new HttpError(422, 'ACCOUNT_ARCHIVED',
      'Archived accounts cannot be used for new transactions. ' +
      'Restore the account first, or choose a different one.');
  }
  return account;
}

function assertCompatibleCurrency(account, currency) {
  if (!account || !currency) return;
  if (account.currency.toUpperCase() !== currency.toUpperCase()) {
    throw new HttpError(
      422,
      'CURRENCY_MISMATCH',
      `Transaction currency (${currency.toUpperCase()}) does not match account currency (${account.currency.toUpperCase()}).`,
    );
  }
}

export const createTransactionController = (type) => {
  const CategoryModel = type === 'INCOME' ? IncomeCategory : ExpenseCategory;

  const requireCategory = async (userId, categoryId) => {
    if (!Types.ObjectId.isValid(categoryId)) {
      throw new HttpError(400, 'INVALID_CATEGORY_ID', 'Category ID is invalid.');
    }
    const category = await CategoryModel.findOne({ _id: categoryId, userId }).select('_id');
    if (!category) throw new HttpError(404, 'CATEGORY_NOT_FOUND', 'Category not found.');
    return category;
  };

  return {
    create: async (req, res) => {
      const userId = req.auth.userId;
      await requireCategory(userId, req.body.categoryId);
      // Phase 12 — validate account ownership, active status, and currency.
      const account = await resolveAccount(userId, req.body.accountId ?? null);
      const settings = await UserSettings.findOne({ userId }).select('currencyCode').lean();
      const currency = (req.body.currency ?? account?.currency ?? settings?.currencyCode ?? 'INR').toUpperCase();
      assertCompatibleCurrency(account, currency);
      const transaction = await Transaction.create({
        ...req.body,
        userId,
        type,
        accountId: account ? account._id : null,
        accountSnapshotName: req.body.accountSnapshotName ?? (account ? account.accountName : null),
        currency,
        clientId: randomUUID(),
        version: 1,
      });
      await appendSyncChange({
        userId,
        entityType: type === 'INCOME' ? 'incomeTransaction' : 'expenseTransaction',
        document: transaction,
      });
      res.status(201).json({ data: transaction });
    },

    list: async (req, res) => {
      const { page, limit, sort, from, to, categoryId, accountId, search } = req.validated.query;
      const filter = { userId: req.auth.userId, type, deletedAt: null };
      if (from || to) {
        filter.date = {};
        if (from) filter.date.$gte = from;
        if (to) filter.date.$lt = to;
      }
      if (categoryId) {
        await requireCategory(req.auth.userId, categoryId);
        filter.categoryId = categoryId;
      }
      if (accountId === 'unassigned') {
        filter.accountId = null;
      } else if (accountId) {
        const account = await resolveAccount(req.auth.userId, accountId, { allowArchived: true });
        filter.accountId = account._id;
      }
      if (search) {
        const safeSearch = new RegExp(escapeRegex(search), 'i');
        filter.$or = [{ name: safeSearch }, { description: safeSearch }, { notes: safeSearch }];
      }
      const sortMap = {
        date_desc: { date: -1, _id: -1 },
        date_asc: { date: 1, _id: 1 },
        amount_desc: { amountMinorUnits: -1, _id: -1 },
        amount_asc: { amountMinorUnits: 1, _id: 1 },
      };
      const [items, total] = await Promise.all([
        Transaction.find(filter).sort(sortMap[sort]).skip((page - 1) * limit).limit(limit).lean(),
        Transaction.countDocuments(filter),
      ]);
      res.json({
        data: items,
        pagination: { page, limit, total, pages: Math.ceil(total / limit) },
      });
    },

    get: async (req, res) => {
      const transaction = await Transaction.findOne({
        _id: req.params.id,
        userId: req.auth.userId,
        type,
        deletedAt: null,
      }).lean();
      if (!transaction) throw new HttpError(404, 'TRANSACTION_NOT_FOUND', 'Transaction not found.');
      res.json({ data: transaction });
    },

    update: async (req, res) => {
      const transaction = await Transaction.findOne({
        _id: req.params.id,
        userId: req.auth.userId,
        type,
        deletedAt: null,
      });
      if (!transaction) throw new HttpError(404, 'TRANSACTION_NOT_FOUND', 'Transaction not found.');
      if (req.body.categoryId) await requireCategory(req.auth.userId, req.body.categoryId);

      const hasAccountPatch = Object.prototype.hasOwnProperty.call(req.body, 'accountId');
      let effectiveAccount = null;
      if (hasAccountPatch) {
        if (req.body.accountId !== null) {
          const sameAsCurrent =
            transaction.accountId != null &&
            transaction.accountId.toString() === req.body.accountId.toString();
          effectiveAccount = await resolveAccount(req.auth.userId, req.body.accountId, {
            allowArchived: sameAsCurrent,
          });
        }
      } else if (transaction.accountId) {
        effectiveAccount = await resolveAccount(req.auth.userId, transaction.accountId.toString(), {
          allowArchived: true,
        });
      }

      const nextCurrency = (req.body.currency ?? transaction.currency).toUpperCase();
      assertCompatibleCurrency(effectiveAccount, nextCurrency);

      Object.assign(transaction, req.body);
      if (hasAccountPatch) {
        transaction.accountId = effectiveAccount ? effectiveAccount._id : null;
        if (!Object.prototype.hasOwnProperty.call(req.body, 'accountSnapshotName')) {
          transaction.accountSnapshotName = effectiveAccount ? effectiveAccount.accountName : null;
        }
      }
      transaction.currency = nextCurrency;
      transaction.version = (transaction.version ?? 1) + 1;
      transaction.lastOperationId = randomUUID();
      await transaction.save();
      await appendSyncChange({
        userId: req.auth.userId,
        entityType: type === 'INCOME' ? 'incomeTransaction' : 'expenseTransaction',
        document: transaction,
      });
      res.json({ data: transaction });
    },

    remove: async (req, res) => {
      const transaction = await Transaction.findOne({
        _id: req.params.id,
        userId: req.auth.userId,
        type,
        deletedAt: null,
      });
      if (!transaction) throw new HttpError(404, 'TRANSACTION_NOT_FOUND', 'Transaction not found.');
      transaction.deletedAt = new Date();
      transaction.version = (transaction.version ?? 1) + 1;
      transaction.lastOperationId = randomUUID();
      await transaction.save();
      await appendSyncChange({
        userId: req.auth.userId,
        entityType: type === 'INCOME' ? 'incomeTransaction' : 'expenseTransaction',
        document: transaction,
        operation: 'DELETE',
      });
      res.status(204).end();
    },
  };
};
