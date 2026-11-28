import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { HttpError } from '../utils/http-error.js';

export function authenticate(req, _res, next) {
  const header = req.get('authorization');
  if (!header?.startsWith('Bearer ')) {
    return next(new HttpError(401, 'AUTH_REQUIRED', 'A valid access token is required.'));
  }
  const token = header.slice(7).trim();
  if (!token) return next(new HttpError(401, 'AUTH_REQUIRED', 'A valid access token is required.'));

  try {
    const payload = jwt.verify(token, env.JWT_ACCESS_SECRET, {
      issuer: env.JWT_ISSUER,
      audience: env.JWT_AUDIENCE,
      algorithms: ['HS256'],
    });
    if (typeof payload !== 'object' || typeof payload.sub !== 'string') {
      throw new Error('Invalid token subject.');
    }
    req.auth = Object.freeze({ userId: payload.sub, username: payload.username });
    next();
  } catch {
    next(new HttpError(401, 'INVALID_ACCESS_TOKEN', 'The access token is invalid or expired.'));
  }
}
