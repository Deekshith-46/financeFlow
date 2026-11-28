import { Router } from 'express';
import * as controller from '../controllers/analytics.controller.js';
import { authenticate } from '../middleware/authenticate.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler } from '../utils/async-handler.js';
import { analyticsRangeSchema, cashflowQuerySchema, monthlyComparisonQuerySchema, topExpensesQuerySchema } from '../validators/analytics.validators.js';

const router = Router();
router.use(authenticate);
router.get('/dashboard', asyncHandler(controller.dashboard));
router.get('/summary', validate(analyticsRangeSchema, 'query'), asyncHandler(controller.summary));
router.get('/income-distribution', validate(analyticsRangeSchema, 'query'), asyncHandler(controller.incomeDistribution));
router.get('/expense-distribution', validate(analyticsRangeSchema, 'query'), asyncHandler(controller.expenseDistribution));
router.get('/cashflow', validate(cashflowQuerySchema, 'query'), asyncHandler(controller.cashflow));
router.get('/monthly-comparison', validate(monthlyComparisonQuerySchema, 'query'), asyncHandler(controller.monthlyComparison));
router.get('/top-expenses', validate(topExpensesQuerySchema, 'query'), asyncHandler(controller.topExpenses));

export { router as analyticsRouter };
