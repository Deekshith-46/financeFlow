import { createHash, randomBytes } from 'node:crypto';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';

export function createAccessToken(user) {
  return jwt.sign(
    { username: user.username, email: user.email },
    env.JWT_ACCESS_SECRET,
    {
      subject: user.id ?? user._id.toString(),
      issuer: env.JWT_ISSUER,
      audience: env.JWT_AUDIENCE,
      expiresIn: env.ACCESS_TOKEN_TTL,
      algorithm: 'HS256',
    },
  );
}

export function createRefreshToken() {
  return randomBytes(48).toString('base64url');
}

export function hashRefreshToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

export function refreshExpiry(from = new Date()) {
  return new Date(from.getTime() + env.REFRESH_TOKEN_DAYS * 24 * 60 * 60 * 1000);
}
