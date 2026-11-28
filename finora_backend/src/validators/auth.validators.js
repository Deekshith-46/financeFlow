import { z } from 'zod';

const passwordSchema = z.string().min(8).max(72).refine((value) => Buffer.byteLength(value, 'utf8') <= 72, 'Password must be at most 72 UTF-8 bytes.');
const usernameSchema = z.string().trim().min(3).max(24).regex(/^[a-zA-Z0-9_.]+$/);
const emailSchema = z.string().trim().email().max(254).transform((value) => value.toLowerCase());

export const registerSchema = z.object({
  username: usernameSchema,
  email: emailSchema,
  displayName: z.string().trim().min(1).max(60).optional(),
  password: passwordSchema,
}).strict();

export const loginSchema = z.object({
  identifier: z.string().trim().min(3).max(254),
  password: z.string().min(1).max(72),
}).strict();

export const refreshSchema = z.object({ refreshToken: z.string().min(40).max(256) }).strict();
export const logoutSchema = refreshSchema;

export const changePasswordSchema = z.object({
  currentPassword: z.string().min(1).max(72),
  newPassword: passwordSchema,
}).strict().refine((value) => value.currentPassword !== value.newPassword, {
  path: ['newPassword'], message: 'New password must differ from the current password.',
});
