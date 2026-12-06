import cors from 'cors';
import express, { type ErrorRequestHandler } from 'express';
import helmet from 'helmet';
import pinoHttp from 'pino-http';
import { rateLimit } from 'express-rate-limit';
import { ZodError } from 'zod';
import { env } from './config/env.js';
import { logger } from './config/logger.js';
import catalogRoutes from './routes/catalog.routes.js';
import catalogV2Routes from './modules/catalog/catalog-v2.routes.js';
import userRoutes from './modules/users/user.routes.js';
import reviewRoutes from './modules/reviews/review.routes.js';
import providerReviewV2Routes from './modules/reviews/provider-review-v2.routes.js';
import watchlistRoutes from './modules/watchlist/watchlist.routes.js';
import providerWatchlistV2Routes from './modules/watchlist/provider-watchlist-v2.routes.js';
import listRoutes from './modules/lists/list.routes.js';
import providerListV2Routes from './modules/lists/provider-list-v2.routes.js';
import { TmdbRequestError, TmdbUnavailableError } from './services/tmdb.service.js';

export const app = express();

app.disable('x-powered-by');
app.use(helmet());
app.use(cors({
  origin(origin, callback) {
    // Native app requests commonly omit Origin. Browser origins must be allowlisted.
    if (!origin) return callback(null, true);
    if (
      env.clientOrigins.includes(origin) ||
      origin.startsWith('http://localhost:') ||
      origin.startsWith('http://127.0.0.1:') ||
      origin.startsWith('https://localhost:') ||
      origin.includes('.onrender.com')
    ) {
      return callback(null, true);
    }
    return callback(new Error('Origin is not allowed by CORS.'));
  },
  credentials: false,
}));
app.use(express.json({ limit: '100kb' }));
app.use((pinoHttp as any)({ logger }));
app.use(rateLimit({ windowMs: 60_000, limit: 90, standardHeaders: 'draft-8', legacyHeaders: false }));

app.get('/', (_req, res) => {
  res.json({
    name: 'FlickRate API',
    status: 'running',
    health: '/api/v1/health',
    endpoints: {
      trending: '/api/v1/catalog/trending',
      moviesPopular: '/api/v1/catalog/movies/popular',
      moviesNowPlaying: '/api/v1/catalog/movies/now-playing',
      moviesUpcoming: '/api/v1/catalog/movies/upcoming',
      moviesTopRated: '/api/v1/catalog/movies/top-rated',
      moviesSearch: '/api/v1/catalog/movies/search?q=query',
      tvPopular: '/api/v1/catalog/tv/popular',
      search: '/api/v1/catalog/search?q=query',
    },
  });
});

app.get('/api', (_req, res) => {
  res.json({
    name: 'FlickRate API',
    status: 'running',
    health: '/api/v1/health',
  });
});

app.get('/api/v1/health', (_req, res) => {
  res.json({
    status: 'ok',
    service: 'flickrate-api',
    tmdbConfigured: Boolean(env.TMDB_API_READ_ACCESS_TOKEN),
    timestamp: new Date().toISOString(),
  });
});
app.get('/api/health', (_req, res) => {
  res.json({
    status: 'ok',
    service: 'flickrate-api',
    tmdbConfigured: Boolean(env.TMDB_API_READ_ACCESS_TOKEN),
    timestamp: new Date().toISOString(),
  });
});

app.use('/api', catalogRoutes);
app.use('/api/v1', catalogRoutes);
app.use('/api/catalog', catalogRoutes);
app.use('/api/v1/catalog', catalogRoutes);
app.use('/api/v2/catalog', catalogV2Routes);
app.use('/api/users', userRoutes);
app.use('/api/v1/users', userRoutes);
app.use('/api/reviews', reviewRoutes);
app.use('/api/v1/reviews', reviewRoutes);
app.use('/api/v2/reviews', providerReviewV2Routes);
app.use('/api/watchlist', watchlistRoutes);
app.use('/api/v1/watchlist', watchlistRoutes);
app.use('/api/v2/watchlist', providerWatchlistV2Routes);
app.use('/api/lists', listRoutes);
app.use('/api/v1/lists', listRoutes);
app.use('/api/v2/lists', providerListV2Routes);

app.use((_req, res) => {
  res.status(404).json({ error: { code: 'NOT_FOUND', message: 'The requested endpoint does not exist.' } });
});

const errorHandler: ErrorRequestHandler = (error, _req, res, _next) => {
  if (error instanceof ZodError) {
    res.status(400).json({ error: { code: 'VALIDATION_ERROR', message: 'The request data is invalid.' } });
    return;
  }
  if (error instanceof TmdbUnavailableError || error instanceof TmdbRequestError) {
    res.status(error.statusCode).json({ error: { code: error.name, message: error.message } });
    return;
  }
  if (error instanceof Error && error.message.includes('CORS')) {
    res.status(403).json({ error: { code: 'CORS_REJECTED', message: 'This browser origin is not allowed.' } });
    return;
  }
  logger.error({ err: error }, 'Unhandled request error');
  res.status(500).json({ error: { code: 'INTERNAL_ERROR', message: 'Something went wrong. Please try again.' } });
};
app.use(errorHandler);
