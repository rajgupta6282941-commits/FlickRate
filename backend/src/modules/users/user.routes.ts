import { Router } from 'express';
import {
  getMe,
  updateMe,
  getUserByUsername,
  searchUsers,
  followUser,
  unfollowUser,
} from './user.controller.js';
import { requireAuth } from '../../middleware/auth.middleware.js';

const router = Router();

router.get('/me', requireAuth, getMe);
router.patch('/me', requireAuth, updateMe);
router.get('/search', searchUsers);
router.get('/:username', getUserByUsername);
router.post('/:userId/follow', requireAuth, followUser);
router.delete('/:userId/follow', requireAuth, unfollowUser);

export default router;
