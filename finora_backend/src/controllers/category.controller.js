import { randomUUID } from 'node:crypto';
import { Transaction } from '../models/transaction.model.js';
import { HttpError } from '../utils/http-error.js';
import { appendSyncChange } from '../services/sync-change.service.js';

export const createCategoryController = (CategoryModel, transactionType) => ({
  create: async (req, res) => {
    const userId = req.auth.userId;
    const name = req.body.name.trim();
    const category = await CategoryModel.create({
      userId,
      ...req.body,
      name,
      normalizedName: name.toLowerCase(),
      clientId: randomUUID(),
      version: 1,
    });
    await appendSyncChange({
      userId,
      entityType: transactionType === 'INCOME' ? 'incomeCategory' : 'expenseCategory',
      document: category,
    });
    res.status(201).json({ data: category });
  },

  list: async (req, res) => {
    const categories = await CategoryModel.find({ userId: req.auth.userId, deletedAt: null })
      .sort({ isDefault: -1, name: 1 })
      .lean();
    res.json({ data: categories });
  },

  update: async (req, res) => {
    const category = await CategoryModel.findOne({ _id: req.params.id, userId: req.auth.userId, deletedAt: null });
    if (!category) throw new HttpError(404, 'CATEGORY_NOT_FOUND', 'Category not found.');
    const name = req.body.name.trim();
    Object.assign(category, req.body, { name, normalizedName: name.toLowerCase() });
    category.version = (category.version ?? 1) + 1;
    category.lastOperationId = randomUUID();
    await category.save();
    await appendSyncChange({
      userId: req.auth.userId,
      entityType: transactionType === 'INCOME' ? 'incomeCategory' : 'expenseCategory',
      document: category,
    });
    res.json({ data: category });
  },

  remove: async (req, res) => {
    const category = await CategoryModel.findOne({ _id: req.params.id, userId: req.auth.userId, deletedAt: null });
    if (!category) throw new HttpError(404, 'CATEGORY_NOT_FOUND', 'Category not found.');
    if (category.isDefault) throw new HttpError(409, 'DEFAULT_CATEGORY_PROTECTED', 'Default categories cannot be deleted.');
    const used = await Transaction.exists({
      userId: req.auth.userId,
      categoryId: category._id,
      type: transactionType,
    });
    if (used) throw new HttpError(409, 'CATEGORY_IN_USE', 'Move or delete its transactions before deleting this category.');
    category.deletedAt = new Date();
    category.version = (category.version ?? 1) + 1;
    category.lastOperationId = randomUUID();
    await category.save();
    await appendSyncChange({
      userId: req.auth.userId,
      entityType: transactionType === 'INCOME' ? 'incomeCategory' : 'expenseCategory',
      document: category,
      operation: 'DELETE',
    });
    res.status(204).end();
  },
});
