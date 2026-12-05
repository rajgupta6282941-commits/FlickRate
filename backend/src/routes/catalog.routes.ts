import { Router } from 'express';
import { z } from 'zod';
import { tmdbGet } from '../services/tmdb.service.js';
import { handleHome, handleSearch, handleDetails } from '../modules/catalog/catalog.controller.js';

const router = Router();

router.get('/home', handleHome);
router.get('/details/:id', handleDetails);

const paginationSchema = z.object({
  page: z.coerce.number().int().min(1).max(500).default(1),
});

const searchSchema = paginationSchema.extend({
  q: z.string().trim().min(1).max(100).optional(),
  query: z.string().trim().min(1).max(100).optional(),
}).refine(data => data.q || data.query, {
  message: 'Enter a search term of up to 100 characters.',
});

const discoverSchema = paginationSchema.extend({
  sort_by: z.string().optional().default('popularity.desc'),
  with_genres: z.string().optional(),
  primary_release_year: z.coerce.number().int().optional(),
});

router.get('/trending', async (req, res, next) => {
  try {
    const page = Number(req.query.page) || 1;
    const [movies, series] = await Promise.all([
      tmdbGet<Record<string, any>>('/trending/movie/week', { language: 'en-US', page: String(page) }),
      tmdbGet<Record<string, any>>('/trending/tv/week', { language: 'en-US', page: String(page) }),
    ]);

    const results = [
      ...((movies.results as any[]) || []).map((item) => ({ ...item, media_type: 'movie' })),
      ...((series.results as any[]) || []).map((item) => ({ ...item, media_type: 'tv' })),
    ].sort((a: any, b: any) => Number(b.popularity ?? 0) - Number(a.popularity ?? 0));

    res.json({ results, page, total_pages: Math.max(Number(movies.total_pages) || 1, Number(series.total_pages) || 1), source: 'tmdb', updatedAt: new Date().toISOString() });
  } catch (error) {
    next(error);
  }
});

router.get('/movies/popular', async (req, res, next) => {
  try {
    const parsed = paginationSchema.safeParse(req.query);
    const page = parsed.success ? parsed.data.page : 1;
    const result = await tmdbGet<Record<string, any>>('/movie/popular', { language: 'en-US', region: 'IN', page: String(page) });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/movies/now-playing', async (req, res, next) => {
  try {
    const parsed = paginationSchema.safeParse(req.query);
    const page = parsed.success ? parsed.data.page : 1;
    const result = await tmdbGet<Record<string, any>>('/movie/now_playing', { language: 'en-US', region: 'IN', page: String(page) });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/movies/upcoming', async (req, res, next) => {
  try {
    const parsed = paginationSchema.safeParse(req.query);
    const page = parsed.success ? parsed.data.page : 1;
    const result = await tmdbGet<Record<string, any>>('/movie/upcoming', { language: 'en-US', region: 'IN', page: String(page) });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/movies/top-rated', async (req, res, next) => {
  try {
    const parsed = paginationSchema.safeParse(req.query);
    const page = parsed.success ? parsed.data.page : 1;
    const result = await tmdbGet<Record<string, any>>('/movie/top_rated', { language: 'en-US', region: 'IN', page: String(page) });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/movies/search', async (req, res, next) => {
  try {
    const parsed = searchSchema.safeParse(req.query);
    if (!parsed.success) {
      res.status(400).json({ error: { code: 'VALIDATION_ERROR', message: 'Enter a search query.' } });
      return;
    }
    const query = parsed.data.q || parsed.data.query!;
    const page = parsed.data.page;
    const result = await tmdbGet<Record<string, any>>('/search/movie', { query, page: String(page), include_adult: 'false', language: 'en-US' });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/movies/discover', async (req, res, next) => {
  try {
    const parsed = discoverSchema.safeParse(req.query);
    const data = parsed.success ? parsed.data : { page: 1, sort_by: 'popularity.desc' };
    const params: Record<string, string> = {
      language: 'en-US',
      region: 'IN',
      sort_by: data.sort_by,
      page: String(data.page),
      include_adult: 'false',
    };
    if (data.with_genres) params.with_genres = data.with_genres;
    if (data.primary_release_year) params.primary_release_year = String(data.primary_release_year);

    const result = await tmdbGet<Record<string, any>>('/discover/movie', params);
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/tv/popular', async (req, res, next) => {
  try {
    const parsed = paginationSchema.safeParse(req.query);
    const page = parsed.success ? parsed.data.page : 1;
    const result = await tmdbGet<Record<string, any>>('/tv/popular', { language: 'en-US', page: String(page) });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/tv/trending', async (req, res, next) => {
  try {
    const parsed = paginationSchema.safeParse(req.query);
    const page = parsed.success ? parsed.data.page : 1;
    const result = await tmdbGet<Record<string, any>>('/trending/tv/week', { language: 'en-US', page: String(page) });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/tv/search', async (req, res, next) => {
  try {
    const parsed = searchSchema.safeParse(req.query);
    if (!parsed.success) {
      res.status(400).json({ error: { code: 'VALIDATION_ERROR', message: 'Enter a search query.' } });
      return;
    }
    const query = parsed.data.q || parsed.data.query!;
    const page = parsed.data.page;
    const result = await tmdbGet<Record<string, any>>('/search/tv', { query, page: String(page), include_adult: 'false', language: 'en-US' });
    res.json({ ...result, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/search', async (req, res, next) => {
  try {
    const parsed = searchSchema.safeParse(req.query);
    if (!parsed.success) {
      res.status(400).json({ error: { code: 'VALIDATION_ERROR', message: 'Enter a search term of up to 100 characters.' } });
      return;
    }
    const query = parsed.data.q || parsed.data.query!;
    const page = parsed.data.page;
    const result = await tmdbGet<Record<string, any>>(
      '/search/multi',
      { query, page: String(page), include_adult: 'false', language: 'en-US' },
    );
    const results = ((result.results as any[]) || []).filter((item) => item.media_type === 'movie' || item.media_type === 'tv');
    res.json({ ...result, results, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

router.get('/:mediaType/:id', async (req, res, next) => {
  try {
    const mediaType = z.enum(['movie', 'tv']).safeParse(req.params.mediaType);
    if (!mediaType.success) {
      return next();
    }
    const id = z.coerce.number().int().positive().safeParse(req.params.id);
    if (!id.success) {
      res.status(400).json({ error: { code: 'INVALID_TITLE', message: 'A valid title ID is required.' } });
      return;
    }
    const result = await tmdbGet<Record<string, any>>(`/${mediaType.data}/${id.data}`, {
      append_to_response: 'credits,videos,recommendations,similar,external_ids,keywords',
      language: 'en-US',
    });
    res.json({ ...result, media_type: mediaType.data, source: 'tmdb' });
  } catch (error) {
    next(error);
  }
});

export default router;
