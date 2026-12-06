import { Router } from 'express';
import { requireAuth } from '../../middleware/auth.middleware.js';
import { requireProviderV2Writes } from '../../middleware/provider-v2-write-gate.middleware.js';
import {
  addProviderWatchlistItem,
  getMyProviderWatchlist,
  removeProviderWatchlistItem,
} from './provider-watchlist-v2.controller.js';

const router = Router();

router.get('/me', requireAuth, getMyProviderWatchlist);
router.post('/', requireAuth, requireProviderV2Writes, addProviderWatchlistItem);
router.delete(
  '/item',
  requireAuth,
  requireProviderV2Writes,
  removeProviderWatchlistItem,
);

export default router;
