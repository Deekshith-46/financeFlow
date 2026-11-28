import { Router } from 'express';
import { authenticate } from '../middleware/authenticate.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler } from '../utils/async-handler.js';
import {
  accountCreateSchema,
  accountUpdateSchema,
  accountIdParamSchema,
  accountSummaryQuerySchema,
  accountTransactionsQuerySchema,
} from '../validators/account.validators.js';
import {
  createAccount,
  listAccounts,
  getAccount,
  updateAccount,
  deleteAccount,
  getAccountSummary,
  listAccountTransactions,
} from '../controllers/account.controller.js';

export const accountRouter = Router();

accountRouter.use(authenticate);

/**
 * POST   /api/v1/accounts              – create account
 * GET    /api/v1/accounts              – list accounts  (?archived=false to exclude archived)
 * GET    /api/v1/accounts/:id          – get single account
 * PUT    /api/v1/accounts/:id          – update account
 * DELETE /api/v1/accounts/:id          – soft-delete / archive
 * GET    /api/v1/accounts/:id/summary  – balance & transaction stats
 */

accountRouter.post(
  '/',
  validate(accountCreateSchema),
  asyncHandler(createAccount),
);

accountRouter.get(
  '/',
  asyncHandler(listAccounts),
);

accountRouter.get(
  '/:id',
  validate(accountIdParamSchema, 'params'),
  asyncHandler(getAccount),
);

accountRouter.put(
  '/:id',
  validate(accountIdParamSchema, 'params'),
  validate(accountUpdateSchema),
  asyncHandler(updateAccount),
);

accountRouter.delete(
  '/:id',
  validate(accountIdParamSchema, 'params'),
  asyncHandler(deleteAccount),
);

accountRouter.get(
  '/:id/summary',
  validate(accountIdParamSchema, 'params'),
  validate(accountSummaryQuerySchema, 'query'),
  asyncHandler(getAccountSummary),
);

accountRouter.get(
  '/:id/transactions',
  validate(accountIdParamSchema, 'params'),
  validate(accountTransactionsQuerySchema, 'query'),
  asyncHandler(listAccountTransactions),
);
