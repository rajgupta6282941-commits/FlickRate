import pino from 'pino';
import { env } from './env.js';

export const logger = pino({
  level: env.NODE_ENV === 'production' ? 'info' : 'debug',
  redact: {
    paths: ['req.headers.authorization', 'TMDB_API_READ_ACCESS_TOKEN', 'MONGODB_URI'],
    censor: '[REDACTED]',
  },
  base: { service: 'flickrate-api' },
});
