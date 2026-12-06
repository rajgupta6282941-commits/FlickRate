import { Router } from 'express';
import {
  getMyWatchlist,
  addToWatchlist,
  removeFromWatchlist,
} from './watchlist.controller.js';
import { requireAuth } from '../../middleware/auth.middleware.js';

const router = Router();

router.get('/me', requireAuth, getMyWatchlist);
router.post('/', requireAuth, addToWatchlist);
router.delete('/:titleId', requireAuth, removeFromWatchlist);

export default router;
