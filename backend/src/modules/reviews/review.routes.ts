import { Router } from 'express';
import {
  getMyReviews,
  getTitleReviews,
  getReviewsByUsername,
  upsertReview,
  deleteReview,
} from './review.controller.js';
import { requireAuth } from '../../middleware/auth.middleware.js';

const router = Router();

router.get('/me', requireAuth, getMyReviews);
router.get('/title/:titleId', getTitleReviews);
router.get('/user/:username', getReviewsByUsername);
router.post('/', requireAuth, upsertReview);
router.delete('/:titleId', requireAuth, deleteReview);

export default router;
