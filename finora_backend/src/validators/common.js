import { z } from 'zod';

export const objectIdSchema = z.string().regex(/^[a-f\d]{24}$/i, 'Expected a MongoDB ObjectId.');
export const dateStringSchema = z.string().datetime({ offset: true }).transform((value) => new Date(value));
export const currencySchema = z.enum(['INR', 'USD', 'GBP', 'EUR', 'AUD', 'CAD', 'AED', 'SGD', 'NZD', 'JPY', 'CHF']);
export const dateFormatSchema = z.enum(['dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd']);
export const numberFormatSchema = z.enum(['en_IN', 'en_US', 'en_GB', 'de_DE']);

export const paginationSchema = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
  sort: z.enum(['date_desc', 'date_asc', 'amount_desc', 'amount_asc']).default('date_desc'),
  from: dateStringSchema.optional(),
  to: dateStringSchema.optional(),
  categoryId: objectIdSchema.optional(),
  accountId: z.union([objectIdSchema, z.literal('unassigned')]).optional(),
  search: z.string().trim().max(100).optional(),
}).strict().superRefine((query, context) => {
  if (query.from && query.to && query.from > query.to) {
    context.addIssue({ code: 'custom', path: ['to'], message: 'to must be on or after from.' });
  }
});
