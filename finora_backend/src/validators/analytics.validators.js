import { z } from 'zod';
import { dateStringSchema } from './common.js';

export const analyticsRangeSchema = z.object({
  from: dateStringSchema.optional(),
  to: dateStringSchema.optional(),
}).strict().superRefine((query, context) => {
  if (query.from && query.to && query.from >= query.to) {
    context.addIssue({ code: 'custom', path: ['to'], message: 'to must be later than from; the end is exclusive.' });
  }
});

export const cashflowQuerySchema = z.object({
  period: z.enum(['weekly', 'monthly', 'quarterly', 'yearly']).default('monthly'),
}).strict();

export const monthlyComparisonQuerySchema = z.object({
  month: z.string().regex(/^\d{4}-\d{2}$/).optional(),
}).strict();

export const topExpensesQuerySchema = analyticsRangeSchema.extend({
  limit: z.coerce.number().int().min(1).max(20).default(5),
}).strict();
