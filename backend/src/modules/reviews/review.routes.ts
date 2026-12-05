import { Router } from 'express';
import {
  getMyReviews,
  upsertReview,
  deleteReview,
} from './review.controller.js';

const router = Router();

router.get('/me', getMyReviews);
router.post('/', upsertReview);
router.delete('/:titleId', deleteReview);

export default router;
