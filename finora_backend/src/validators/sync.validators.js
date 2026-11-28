import { z } from 'zod';

const syncOperationSchema = z.object({
  operationId: z.string().uuid(),
  clientId: z.string().min(1).max(128),
  entityType: z.enum(['incomeCategory', 'expenseCategory', 'incomeTransaction', 'expenseTransaction', 'account']),
  operation: z.enum(['CREATE', 'UPDATE', 'DELETE']),
  baseVersion: z.number().int().min(0).max(Number.MAX_SAFE_INTEGER),
  payload: z.record(z.string(), z.unknown()).default({}),
}).strict();

export const syncPushSchema = z.object({
  operations: z.array(syncOperationSchema).min(1).max(100),
}).strict();

export const syncPullSchema = z.object({
  cursor: z.coerce.number().int().min(0).default(0),
  limit: z.coerce.number().int().min(1).max(500).default(200),
}).strict();
