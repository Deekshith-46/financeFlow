import mongoose from 'mongoose';
import { env } from './env.js';

function normalizeMongoUri(uri) {
  if (!uri) return uri;
  const parsed = new URL(uri);
  parsed.searchParams.set('retryWrites', 'false');
  return parsed.toString();
}

export async function connectDatabase(uri = env.MONGODB_URI) {
  mongoose.set('strictQuery', true);
  const normalizedUri = normalizeMongoUri(uri);
  await mongoose.connect(normalizedUri, {
    autoIndex: env.NODE_ENV !== 'production',
    serverSelectionTimeoutMS: 10_000,
  });
  return mongoose.connection;
}

export async function disconnectDatabase() {
  await mongoose.disconnect();
}
