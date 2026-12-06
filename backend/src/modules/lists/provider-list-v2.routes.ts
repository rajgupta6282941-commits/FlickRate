import { Router } from 'express';
import { requireAuth } from '../../middleware/auth.middleware.js';
import { requireProviderV2Writes } from '../../middleware/provider-v2-write-gate.middleware.js';
import {
  deleteProviderList,
  getMyProviderLists,
  getProviderList,
  upsertProviderList,
} from './provider-list-v2.controller.js';

const router = Router();

router.get('/me', requireAuth, getMyProviderLists);
router.get('/:id', requireAuth, getProviderList);
router.post('/', requireAuth, requireProviderV2Writes, upsertProviderList);
router.delete('/:id', requireAuth, requireProviderV2Writes, deleteProviderList);

export default router;
