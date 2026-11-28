import { createApp } from './app.js';
import { connectDatabase, disconnectDatabase } from './config/database.js';
import { env } from './config/env.js';

try {
  await connectDatabase();
  console.log('MongoDB connected successfully.');
} catch (error) {
  let host = 'configured MongoDB host';
  try {
    host = new URL(env.MONGODB_URI).host;
  } catch {
    // Keep the diagnostic useful without echoing a possibly malformed secret URI.
  }
  console.error(
    `Finora API could not connect to MongoDB at ${host}. ` +
      'Check finora_backend/.env, confirm MONGODB_URI points to a running MongoDB/Atlas cluster, and verify network access. ' +
      'The API was not started. No connection string or credentials were logged.',
  );
  process.exitCode = 1;
}

if (process.exitCode === 1) {
  process.exit();
}

const app = createApp();
const server = app.listen(env.PORT, () => {
  console.log(`Finora API listening on port ${env.PORT}`);
});

async function shutdown(signal) {
  console.log(`Received ${signal}; shutting down.`);
  server.close(async () => {
    await disconnectDatabase();
    process.exit(0);
  });
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
