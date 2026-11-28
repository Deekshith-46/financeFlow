import { z } from 'zod';
import { currencySchema, dateStringSchema, objectIdSchema } from './common.js';

export const categoryBodySchema = z.object({
  name         : z.string().trim().min(1).max(32),
  iconCodePoint: z.number().int().min(0).max(0x10ffff),
  colorValue   : z.number().int().min(0).max(0xffffffff),
}).strict();

export const transactionBodySchema = z.object({
  categoryId      : objectIdSchema,
  name            : z.string().trim().min(1).max(100),
  amountMinorUnits: z.number().int().positive().max(Number.MAX_SAFE_INTEGER),
  currency        : currencySchema.optional(),
  date            : dateStringSchema,
  description     : z.string().max(500).default(''),
  notes           : z.string().max(2000).default(''),
  // Phase 12 — optional; null means legacy / unassigned.
  accountId          : objectIdSchema.nullable().optional(),
  accountClientId    : z.string().min(1).max(80).nullable().optional(),
  accountSnapshotName: z.string().max(60).nullable().optional(),
}).strict();

export const transactionUpdateSchema = transactionBodySchema.partial().strict().refine(
  (value) => Object.keys(value).length > 0,
  'At least one field is required.',
);
