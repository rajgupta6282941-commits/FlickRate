import { Request, Response, NextFunction } from 'express';
import { User } from './user.model.js';
import { Review } from '../reviews/review.model.js';

export async function getMe(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = (req.headers['x-firebase-uid'] || req.query.uid) as string;
    if (!uid) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    let user = await User.findOne({ uid }).populate(
      'followers following',
      'name username avatar',
    );
    if (!user) {
      const email = (req.headers['x-firebase-email'] ||
        'user@flickrate.local') as string;
      const baseUsername = email.split('@')[0] || 'cinephile';
      const username = `${baseUsername}_${Math.floor(Math.random() * 9000 + 1000)}`;
      user = await User.create({
        uid,
        email,
        name: 'Movie Enthusiast',
        username,
      });
    }
    res.json({ user });
  } catch (err) {
    next(err);
  }
}

export async function updateMe(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = (req.headers['x-firebase-uid'] || req.body.uid) as string;
    if (!uid) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    const { name, username, bio, avatar, cover, favoriteGenres } = req.body;
    const updateData: Record<string, any> = {};
    if (name) updateData.name = name;
    if (username) {
      const cleanUsername = username.trim().replace('@', '');
      const existing = await User.findOne({
        username: new RegExp(`^${cleanUsername}$`, 'i'),
        uid: { $ne: uid },
      });
      if (existing) {
        res.status(400).json({
          error: {
            code: 'USERNAME_TAKEN',
            message: 'Username is already taken.',
          },
        });
        return;
      }
      updateData.username = cleanUsername;
    }
    if (bio !== undefined) updateData.bio = bio;
    if (avatar !== undefined) updateData.avatar = avatar;
    if (cover !== undefined) updateData.cover = cover;
    if (favoriteGenres) updateData.favoriteGenres = favoriteGenres;

    const user = await User.findOneAndUpdate(
      { uid },
      { $set: updateData },
      { new: true },
    );
    if (!user) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }

    const reviewUpdate: Record<string, any> = {};
    if (updateData.name) reviewUpdate.name = updateData.name;
    if (updateData.username) reviewUpdate.username = updateData.username;
    if (Object.keys(reviewUpdate).length > 0) {
      await Review.updateMany({ uid }, { $set: reviewUpdate });
    }

    res.json({ user });
  } catch (err) {
    next(err);
  }
}

export async function getUserByUsername(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const rawUsername = (req.params.username || '') as string;
    const cleanUsername = rawUsername.toLowerCase().replace('@', '').trim();
    const user = await User.findOne({
      $or: [
        { username: new RegExp(`^${cleanUsername}$`, 'i') },
        { uid: cleanUsername },
      ],
    }).populate('followers following', 'name username avatar');
    if (!user) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }
    res.json({ user });
  } catch (err) {
    next(err);
  }
}

export async function searchUsers(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const query = (req.query.q || '') as string;
    const users = await User.find({
      $or: [
        { username: new RegExp(query, 'i') },
        { name: new RegExp(query, 'i') },
      ],
    })
      .limit(20)
      .select('name username avatar bio');
    res.json({ users });
  } catch (err) {
    next(err);
  }
}

export async function followUser(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.headers['x-firebase-uid'] as string;
    const targetUserId = req.params.userId;
    if (!uid) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    const currentUser = await User.findOne({ uid });
    const targetUser = await User.findById(targetUserId);
    if (!currentUser || !targetUser) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }
    if (currentUser._id.toString() === targetUser._id.toString()) {
      res.status(400).json({
        error: { code: 'INVALID_ACTION', message: 'Cannot follow yourself.' },
      });
      return;
    }

    if (!currentUser.following.includes(targetUser._id)) {
      currentUser.following.push(targetUser._id);
      await currentUser.save();
    }
    if (!targetUser.followers.includes(currentUser._id)) {
      targetUser.followers.push(currentUser._id);
      await targetUser.save();
    }
    res.json({ success: true, followingCount: currentUser.following.length });
  } catch (err) {
    next(err);
  }
}

export async function unfollowUser(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.headers['x-firebase-uid'] as string;
    const targetUserId = req.params.userId;
    if (!uid) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    const currentUser = await User.findOne({ uid });
    const targetUser = await User.findById(targetUserId);
    if (!currentUser || !targetUser) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }

    currentUser.following = currentUser.following.filter(
      (id) => id.toString() !== targetUser._id.toString(),
    );
    await currentUser.save();

    targetUser.followers = targetUser.followers.filter(
      (id) => id.toString() !== currentUser._id.toString(),
    );
    await targetUser.save();

    res.json({ success: true, followingCount: currentUser.following.length });
  } catch (err) {
    next(err);
  }
}
