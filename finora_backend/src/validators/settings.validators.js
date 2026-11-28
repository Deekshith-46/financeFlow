import { z } from 'zod';
import { currencySchema, dateFormatSchema, numberFormatSchema } from './common.js';

export const profileUpdateSchema = z.object({
  username: z.string().trim().min(3).max(24).regex(/^[a-zA-Z0-9_.]+$/).optional(),
  email: z.string().trim().email().max(254).transform((value) => value.toLowerCase()).optional(),
  displayName: z.string().trim().min(1).max(60).optional(),
  profileImageUrl: z
    .string()
    .max(600000)
    .refine(
      (value) =>
        /^https?:\/\/.+/i.test(value) ||
        /^data:image\/(png|jpeg|jpg|webp|gif);base64,[a-zA-Z0-9+/=]+$/i.test(value),
      'Profile image must be a valid URL or base64 image data URI.',
    )
    .nullable()
    .optional(),
}).strict().refine((value) => Object.keys(value).length > 0, 'At least one profile field is required.');

export const settingsUpdateSchema = z.object({
  currencyCode: currencySchema.optional(),
  themeMode: z.enum(['system', 'light', 'dark']).optional(),
  dateFormat: dateFormatSchema.optional(),
  numberFormat: numberFormatSchema.optional(),
  languageCode: z.enum(['en']).optional(),
  security: z.object({
    appLockEnabled: z.boolean().optional(),
    biometricEnabled: z.boolean().optional(),
  }).strict().optional(),
}).strict().refine((value) => Object.keys(value).length > 0, 'At least one setting is required.');
