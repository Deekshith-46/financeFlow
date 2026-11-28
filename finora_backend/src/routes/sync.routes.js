import { Router } from 'express';
import * as controller from '../controllers/sync.controller.js';
import { authenticate } from '../middleware/authenticate.js';
import { validate } from '../middleware/validate.js';
import { asyncHandler } from '../utils/async-handler.js';
import { syncPullSchema, syncPushSchema } from '../validators/sync.validators.js';

const router = Router();
router.use(authenticate);
router.post('/push', validate(syncPushSchema), asyncHandler(controller.push));
router.get('/pull', validate(syncPullSchema, 'query'), asyncHandler(controller.pull));
router.get('/status', asyncHandler(controller.getStatus));

export { router as syncRouter };
