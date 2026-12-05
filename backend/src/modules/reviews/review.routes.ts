import { Router } from 'express';
import {
  getMyReviews,
  getTitleReviews,
  getReviewsByUsername,
  upsertReview,
  deleteReview,
} from './review.controller.js';

const router = Router();

router.get('/me', getMyReviews);
router.get('/title/:titleId', getTitleReviews);
router.get('/user/:username', getReviewsByUsername);
router.post('/', upsertReview);
router.delete('/:titleId', deleteReview);

export default router;
