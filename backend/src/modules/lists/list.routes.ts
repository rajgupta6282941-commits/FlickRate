import { Router } from 'express';
import {
  getMyLists,
  upsertList,
  deleteList,
} from './list.controller.js';

const router = Router();

router.get('/me', getMyLists);
router.post('/', upsertList);
router.delete('/:id', deleteList);

export default router;
