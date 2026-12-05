import { Router } from 'express';
import {
  getMe,
  updateMe,
  getUserByUsername,
  searchUsers,
  followUser,
  unfollowUser,
} from './user.controller.js';

const router = Router();

router.get('/me', getMe);
router.patch('/me', updateMe);
router.get('/search', searchUsers);
router.get('/:username', getUserByUsername);
router.post('/:userId/follow', followUser);
router.delete('/:userId/follow', unfollowUser);

export default router;
