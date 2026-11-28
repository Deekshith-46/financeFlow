import mongoose from 'mongoose';
import { ZodError } from 'zod';
import { env } from '../config/env.js';
import { HttpError } from '../utils/http-error.js';

export function notFoundHandler(req, _res, next) {
  next(new HttpError(404, 'NOT_FOUND', `Route ${req.method} ${req.path} was not found.`));
}

export function errorHandler(error, _req, res, _next) {
  let status = error instanceof HttpError ? error.status : 500;
  let code = error instanceof HttpError ? error.code : 'INTERNAL_ERROR';
  let message = error instanceof HttpError ? error.message : 'An unexpected server error occurred.';
  let details = error instanceof HttpError ? error.details : undefined;

  if (error instanceof ZodError) {
    status = 400;
    code = 'VALIDATION_ERROR';
    message = 'Request validation failed.';
    details = error.issues.map(({ path, message: issueMessage }) => ({ path: path.join('.'), message: issueMessage }));
  } else if (error instanceof mongoose.Error.ValidationError) {
    status = 400;
    code = 'MODEL_VALIDATION_ERROR';
    message = 'The submitted data is invalid.';
    details = Object.values(error.errors).map((item) => ({ path: item.path, message: item.message }));
  } else if (error?.code === 11000) {
    status = 409;
    code = 'DUPLICATE_RESOURCE';
    message = 'A record with one of these values already exists.';
  } else if (error?.name === 'CastError') {
    status = 400;
    code = 'INVALID_ID';
    message = 'A supplied identifier is invalid.';
  }

  if (env.NODE_ENV !== 'test' && status >= 500) {
    // Do not log request bodies, passwords, bearer tokens, refresh tokens, or database URIs.
    console.error(`[${code}] ${error?.name ?? 'Error'}: ${error?.message ?? 'unknown error'}`);
  }

  const body = { error: { code, message } };
  if (details) body.error.details = details;
  if (env.NODE_ENV !== 'production' && status >= 500) body.error.requestId = res.getHeader('x-request-id');
  res.status(status).json(body);
}
