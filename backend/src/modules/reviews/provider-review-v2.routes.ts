import { Router } from 'express';
import { requireAuth } from '../../middleware/auth.middleware.js';
import { requireProviderV2Writes } from '../../middleware/provider-v2-write-gate.middleware.js';
import {
  deleteProviderReview,
  getMyProviderReviews,
  getProviderTitleReviews,
  upsertProviderReview,
} from './provider-review-v2.controller.js';

const router = Router();

router.get('/me', requireAuth, getMyProviderReviews);
router.get('/title', getProviderTitleReviews);
router.post('/', requireAuth, requireProviderV2Writes, upsertProviderReview);
router.delete(
  '/title',
  requireAuth,
  requireProviderV2Writes,
  deleteProviderReview,
);

export default router;
