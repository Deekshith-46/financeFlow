import { randomUUID } from 'node:crypto';
import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import morgan from 'morgan';
import swaggerUi from 'swagger-ui-express';
import mongoose from 'mongoose';
import { env } from './config/env.js';
import { openapi } from './config/openapi.js';
import { authRouter } from './routes/auth.routes.js';
import { incomeRouter, expenseRouter } from './routes/finance.routes.js';
import { analyticsRouter } from './routes/analytics.routes.js';
import { settingsRouter } from './routes/settings.routes.js';
import { syncRouter } from './routes/sync.routes.js';
import { accountRouter } from './routes/account.routes.js';
import { errorHandler, notFoundHandler } from './middleware/error-handler.js';

export function createApp() {
  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', env.NODE_ENV === 'production' ? 1 : false);
  app.use((req, res, next) => {
    const requestId = randomUUID();
    req.requestId = requestId;
    res.setHeader('x-request-id', requestId);
    next();
  });
  app.use(helmet());
  app.use(cors({
    origin(origin, callback) {
      const localDevelopmentOrigin =
        env.NODE_ENV !== 'production' &&
        /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin ?? '');
      if (
        !origin ||
        env.corsOrigins.includes(origin) ||
        localDevelopmentOrigin
      ) {
        return callback(null, true);
      }
      return callback(null, false);
    },
    methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Authorization', 'Content-Type'],
    maxAge: 600,
  }));
  app.use(express.json({ limit: '64kb', strict: true }));
  if (env.NODE_ENV !== 'test') app.use(morgan('tiny'));

  app.get('/health', (_req, res) => {
    const connected = mongoose.connection.readyState === 1;
    res.status(connected ? 200 : 503).json({ status: connected ? 'ok' : 'starting', database: connected ? 'connected' : 'disconnected' });
  });
  app.get('/openapi.json', (_req, res) => res.json(openapi));
  app.use('/docs', swaggerUi.serve, swaggerUi.setup(openapi, { explorer: true }));

  const api = express.Router();
  api.use('/auth', authRouter);
  api.use('/income', incomeRouter);
  api.use('/expense', expenseRouter);
  api.use('/analytics', analyticsRouter);
  api.use('/settings', settingsRouter);
  api.use('/sync', syncRouter);
  api.use('/accounts', accountRouter);
  app.use('/api/v1', api);

  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}
