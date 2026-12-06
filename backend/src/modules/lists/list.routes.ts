import { Router } from 'express';
import {
  getMyLists,
  upsertList,
  deleteList,
} from './list.controller.js';
import { requireAuth } from '../../middleware/auth.middleware.js';

const router = Router();

router.get('/me', requireAuth, getMyLists);
router.post('/', requireAuth, upsertList);
router.delete('/:id', requireAuth, deleteList);

export default router;
