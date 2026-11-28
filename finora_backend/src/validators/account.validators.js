import { z } from 'zod';
import { currencySchema, dateStringSchema, objectIdSchema } from './common.js';
import { ACCOUNT_TYPES } from '../models/account.model.js';

const accountTypeSchema = z.enum(ACCOUNT_TYPES);

// ── Reusable field definitions ────────────────────────────────────────────────

const accountNameField = z.string().trim().min(1).max(60);
const institutionNameField = z.string().trim().max(80).default('');
const accountNumberLastFourField = z
  .string()
  .regex(/^\d{4}$/, 'Must be exactly 4 digits.')
  .nullable()
  .default(null);
const iconCodePointField = z
  .number()
  .int()
  .min(0)
  .max(0x10ffff)
  .default(0xe559);
const colorValueField = z
  .number()
  .int()
  .min(0)
  .max(0xffffffff)
  .default(0xff6eade5);
const descriptionField = z.string().max(500).default('');
const notesField = z.string().max(2000).default('');

// ── Create ────────────────────────────────────────────────────────────────────

export const accountCreateSchema = z
  .object({
    clientId             : z.string().min(1).max(80).optional(),
    accountName          : accountNameField,
    accountType          : accountTypeSchema,
    institutionName      : institutionNameField,
    accountNumberLastFour: accountNumberLastFourField,
    currency             : currencySchema.default('INR'),
    iconCodePoint        : iconCodePointField,
    colorValue           : colorValueField,
    description          : descriptionField,
    notes                : notesField,
  })
  .strict();

// ── Update (all fields optional, at least one required) ───────────────────────

export const accountUpdateSchema = z
  .object({
    accountName          : accountNameField.optional(),
    accountType          : accountTypeSchema.optional(),
    institutionName      : institutionNameField.optional(),
    accountNumberLastFour: accountNumberLastFourField.optional(),
    currency             : currencySchema.optional(),
    iconCodePoint        : iconCodePointField.optional(),
    colorValue           : colorValueField.optional(),
    description          : descriptionField.optional(),
    notes                : notesField.optional(),
    isArchived           : z.boolean().optional(),
    isActive             : z.boolean().optional(),
  })
  .strict()
  .refine(
    (v) => Object.keys(v).length > 0,
    'At least one field is required for an update.',
  );

// ── Params ────────────────────────────────────────────────────────────────────

export const accountIdParamSchema = z
  .object({ id: objectIdSchema })
  .strict();

// ── Summary query ─────────────────────────────────────────────────────────────

export const accountSummaryQuerySchema = z
  .object({
    from: dateStringSchema.optional(),
    to  : dateStringSchema.optional(),
  })
  .strict()
  .superRefine((v, ctx) => {
    if (v.from && v.to && v.from > v.to) {
      ctx.addIssue({
        code   : 'custom',
        path   : ['to'],
        message: '`to` must be on or after `from`.',
      });
    }
  });

export const accountTransactionsQuerySchema = z
  .object({
    page  : z.coerce.number().int().min(1).default(1),
    limit : z.coerce.number().int().min(1).max(100).default(25),
    sort  : z.enum(['date_desc', 'date_asc', 'amount_desc', 'amount_asc']).default('date_desc'),
    type  : z.enum(['all', 'INCOME', 'EXPENSE']).default('all'),
    from  : dateStringSchema.optional(),
    to    : dateStringSchema.optional(),
    search: z.string().trim().max(100).optional(),
  })
  .strict()
  .superRefine((v, ctx) => {
    if (v.from && v.to && v.from > v.to) {
      ctx.addIssue({
        code   : 'custom',
        path   : ['to'],
        message: '`to` must be on or after `from`.',
      });
    }
  });
