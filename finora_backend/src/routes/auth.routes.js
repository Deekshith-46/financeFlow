import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import * as controller from '../controllers/auth.controller.js';
import { authenticate } from '../middleware/authenticate.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler } from '../utils/async-handler.js';
import { changePasswordSchema, loginSchema, logoutSchema, refreshSchema, registerSchema } from '../validators/auth.validators.js';
import { profileUpdateSchema } from '../validators/settings.validators.js';

const router = Router();
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: { error: { code: 'AUTH_RATE_LIMITED', message: 'Too many authentication attempts. Try again later.' } },
});

router.post('/register', authLimiter, validate(registerSchema), asyncHandler(controller.register));
router.post('/login', authLimiter, validate(loginSchema), asyncHandler(controller.login));
router.post('/refresh', authLimiter, validate(refreshSchema), asyncHandler(controller.refresh));
router.post('/logout', validate(logoutSchema), asyncHandler(controller.logout));
router.get('/me', authenticate, asyncHandler(controller.me));
router.patch('/me', authenticate, validate(profileUpdateSchema), asyncHandler(controller.updateMe));
router.post('/change-password', authenticate, validate(changePasswordSchema), asyncHandler(controller.changePassword));
router.delete('/me', authenticate, asyncHandler(controller.deleteMe));

export { router as authRouter };
