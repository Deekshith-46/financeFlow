import { Router } from 'express';
import { ExpenseCategory } from '../models/expense-category.model.js';
import { IncomeCategory } from '../models/income-category.model.js';
import { authenticate } from '../middleware/authenticate.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler } from '../utils/async-handler.js';
import { objectIdSchema, paginationSchema } from '../validators/common.js';
import { categoryBodySchema, transactionBodySchema, transactionUpdateSchema } from '../validators/finance.validators.js';
import { createCategoryController } from '../controllers/category.controller.js';
import { createTransactionController } from '../controllers/transaction.controller.js';
import { z } from 'zod';

const idSchema = z.object({ id: objectIdSchema }).strict();
const categoryUpdateSchema = categoryBodySchema.partial().strict().refine(
  (value) => Object.keys(value).length > 0,
  'At least one category field is required.',
);

function createFinanceRouter(type, CategoryModel) {
  const router = Router();
  router.use(authenticate);
  const category = createCategoryController(CategoryModel, type);
  const transaction = createTransactionController(type);

  router.post('/categories', validate(categoryBodySchema), asyncHandler(category.create));
  router.get('/categories', asyncHandler(category.list));
  router.patch('/categories/:id', validate(idSchema, 'params'), validate(categoryUpdateSchema), asyncHandler(category.update));
  router.delete('/categories/:id', validate(idSchema, 'params'), asyncHandler(category.remove));

  router.post('/transactions', validate(transactionBodySchema), asyncHandler(transaction.create));
  router.get('/transactions', validate(paginationSchema, 'query'), asyncHandler(transaction.list));
  router.get('/transactions/:id', validate(idSchema, 'params'), asyncHandler(transaction.get));
  router.patch('/transactions/:id', validate(idSchema, 'params'), validate(transactionUpdateSchema), asyncHandler(transaction.update));
  router.delete('/transactions/:id', validate(idSchema, 'params'), asyncHandler(transaction.remove));
  return router;
}

export const incomeRouter = createFinanceRouter('INCOME', IncomeCategory);
export const expenseRouter = createFinanceRouter('EXPENSE', ExpenseCategory);
