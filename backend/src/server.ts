import mongoose from 'mongoose';
import { app } from './app.js';
import { env } from './config/env.js';
import { logger } from './config/logger.js';

async function start(): Promise<void> {
  if (env.MONGODB_URI) {
    await mongoose.connect(env.MONGODB_URI, { serverSelectionTimeoutMS: 8_000 });
    logger.info('MongoDB connected.');
  } else {
    logger.warn('MONGODB_URI is not configured. Cloud persistence is not enabled in this starter.');
  }

  const server = app.listen(env.PORT, () => {
    logger.info({ port: env.PORT, environment: env.NODE_ENV }, 'FlickRate API is listening.');
  });

  const shutdown = (signal: string): void => {
    logger.info({ signal }, 'Shutting down gracefully.');
    server.close(() => {
      void mongoose.disconnect().finally(() => process.exit(0));
    });
  };

  process.once('SIGINT', () => shutdown('SIGINT'));
  process.once('SIGTERM', () => shutdown('SIGTERM'));
}

start().catch((error: unknown) => {
  logger.fatal({ err: error }, 'Failed to start FlickRate API.');
  process.exit(1);
});
