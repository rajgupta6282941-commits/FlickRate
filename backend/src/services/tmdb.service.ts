import { env } from '../config/env.js';

export class TmdbUnavailableError extends Error {
  statusCode = 503;
  constructor(message = 'TMDB is not configured. Add TMDB_API_READ_ACCESS_TOKEN to backend/.env.') {
    super(message);
    this.name = 'TmdbUnavailableError';
  }
}

export class TmdbRequestError extends Error {
  statusCode: number;
  constructor(statusCode: number, message: string) {
    super(message);
    this.name = 'TmdbRequestError';
    this.statusCode = statusCode;
  }
}

const cache = new Map<string, { data: unknown; expiresAt: number }>();
const CACHE_TTL_MS = 5 * 60 * 1000;

export async function tmdbGet<T>(path: string, params: Record<string, string> = {}): Promise<T> {
  if (!env.TMDB_API_READ_ACCESS_TOKEN) throw new TmdbUnavailableError();

  const url = new URL(`https://api.themoviedb.org/3${path}`);
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== '') {
      url.searchParams.set(key, value);
    }
  }

  const cacheKey = url.toString();
  const cached = cache.get(cacheKey);
  const now = Date.now();
  if (cached && cached.expiresAt > now) {
    return cached.data as T;
  }

  const response = await fetch(url, {
    method: 'GET',
    headers: {
      Authorization: `Bearer ${env.TMDB_API_READ_ACCESS_TOKEN}`,
      Accept: 'application/json',
    },
    signal: AbortSignal.timeout(8_000),
  });

  if (!response.ok) {
    const safeMessage = response.status === 401
      ? 'TMDB rejected the configured token. Check the API Read Access Token.'
      : response.status === 429
        ? 'TMDB rate limit reached. Try again shortly.'
        : `TMDB request failed with status ${response.status}.`;
    throw new TmdbRequestError(response.status === 429 ? 429 : response.status === 401 ? 502 : 502, safeMessage);
  }

  const data = await response.json() as T;
  cache.set(cacheKey, { data, expiresAt: now + CACHE_TTL_MS });
  return data;
}
