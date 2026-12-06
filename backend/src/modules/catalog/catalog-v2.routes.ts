import { Router } from 'express';
import { requireAuth } from '../../middleware/auth.middleware.js';
import { requireProviderV2Writes } from '../../middleware/provider-v2-write-gate.middleware.js';
import {
  getCatalogHomeV2,
  getCatalogDetailsV2,
  getCatalogTitleV2,
  getPopularMoviesV2,
  getPopularTvV2,
  searchMoviesV2,
  searchTvV2,
  getTrendingMoviesV2,
  getTrendingTvV2,
  registerCatalogIdentityV2,
} from './catalog-v2.controller.js';

const router = Router();

router.get('/home', getCatalogHomeV2);
router.get('/movies/trending', getTrendingMoviesV2);
router.get('/tv/trending', getTrendingTvV2);
router.get('/movies/popular', getPopularMoviesV2);
router.get('/tv/popular', getPopularTvV2);
router.get('/movies/search', searchMoviesV2);
router.get('/tv/search', searchTvV2);
router.get('/titles', getCatalogTitleV2);
router.get('/details', getCatalogDetailsV2);
router.post(
  '/identities',
  requireAuth,
  requireProviderV2Writes,
  registerCatalogIdentityV2,
);

export default router;
