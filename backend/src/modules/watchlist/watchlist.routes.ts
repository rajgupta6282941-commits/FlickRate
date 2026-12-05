import { Router } from 'express';
import {
  getMyWatchlist,
  addToWatchlist,
  removeFromWatchlist,
} from './watchlist.controller.js';

const router = Router();

router.get('/me', getMyWatchlist);
router.post('/', addToWatchlist);
router.delete('/:titleId', removeFromWatchlist);

export default router;
