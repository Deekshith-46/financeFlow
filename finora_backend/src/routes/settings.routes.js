import { Router } from 'express';
import * as controller from '../controllers/settings.controller.js';
import { authenticate } from '../middleware/authenticate.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler } from '../utils/async-handler.js';
import { settingsUpdateSchema } from '../validators/settings.validators.js';

const router = Router();
router.use(authenticate);
router.get('/', asyncHandler(controller.getSettings));
router.patch('/', validate(settingsUpdateSchema), asyncHandler(controller.updateSettings));

export { router as settingsRouter };
