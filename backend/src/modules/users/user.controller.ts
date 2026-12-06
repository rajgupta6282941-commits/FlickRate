import { Request, Response, NextFunction } from 'express';
import { startSession } from 'mongoose';
import { User } from './user.model.js';
import { Review } from '../reviews/review.model.js';
import { AuthenticatedRequest } from '../../middleware/auth.middleware.js';
import {
  toPublicUserDto,
  toPublicUserReferenceDto,
  toPublicUserSummaryDto,
  toSelfUserDto,
} from './user.dto.js';

export async function getMe(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.user?.uid;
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
      const email = `${uid}@flickrate.local`;
      const baseUsername = 'user';
      const username = `${baseUsername}_${Math.floor(Math.random() * 9000 + 1000)}`;
      user = await User.create({
        uid,
        email,
        name: 'Movie Enthusiast',
        username,
      });
    }
    res.json({ user: toSelfUserDto(user) });
  } catch (err) {
    next(err);
  }
}

export async function updateMe(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.user?.uid;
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

    res.json({ user: toSelfUserDto(user) });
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
      username: new RegExp(`^${cleanUsername}$`, 'i'),
    })
      .select('name username bio avatar cover favoriteGenres followers following')
      .populate('followers following', 'name username avatar bio');
    if (!user) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }
    res.json({ user: toPublicUserDto(user) });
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
    res.json({ users: users.map(toPublicUserSummaryDto) });
  } catch (err) {
    next(err);
  }
}

export async function followUser(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const session = await startSession();
  session.startTransaction();
  try {
    const uid = req.user?.uid;
    const targetUserId = req.params.userId;
    if (!uid) {
      await session.endSession();
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    const currentUser = await User.findOne({ uid }).session(session);
    const targetUser = await User.findById(targetUserId).session(session);
    if (!currentUser || !targetUser) {
      await session.abortTransaction();
      await session.endSession();
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }
    if (currentUser._id.toString() === targetUser._id.toString()) {
      await session.abortTransaction();
      await session.endSession();
      res.status(400).json({
        error: { code: 'INVALID_ACTION', message: 'Cannot follow yourself.' },
      });
      return;
    }

    await User.updateOne(
      { _id: currentUser._id },
      { $addToSet: { following: targetUser._id } },
      { session },
    );
    await User.updateOne(
      { _id: targetUser._id },
      { $addToSet: { followers: currentUser._id } },
      { session },
    );

    await session.commitTransaction();
    await session.endSession();

    const updatedCurrent = await User.findOne({ uid }).select('following');
    res.json({ success: true, followingCount: updatedCurrent?.following.length ?? 0 });
  } catch (err) {
    await session.abortTransaction();
    await session.endSession();
    next(err);
  }
}

export async function unfollowUser(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const session = await startSession();
  session.startTransaction();
  try {
    const uid = req.user?.uid;
    const targetUserId = req.params.userId;
    if (!uid) {
      await session.endSession();
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    const currentUser = await User.findOne({ uid }).session(session);
    const targetUser = await User.findById(targetUserId).session(session);
    if (!currentUser || !targetUser) {
      await session.abortTransaction();
      await session.endSession();
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }

    await User.updateOne(
      { _id: currentUser._id },
      { $pull: { following: targetUser._id } },
      { session },
    );
    await User.updateOne(
      { _id: targetUser._id },
      { $pull: { followers: currentUser._id } },
      { session },
    );

    await session.commitTransaction();
    await session.endSession();

    const updatedCurrent = await User.findOne({ uid }).select('following');
    res.json({ success: true, followingCount: updatedCurrent?.following.length ?? 0 });
  } catch (err) {
    await session.abortTransaction();
    await session.endSession();
    next(err);
  }
}

export async function getFollowers(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const userId = req.params.userId;
    const user = await User.findById(userId).select('followers').populate(
      'followers',
      'name username avatar bio',
    );
    if (!user) {
      res.status(404).json({
        error: { code: 'NOT_FOUND', message: 'User not found.' },
      });
      return;
    }
    res.json({ users: user.followers.map(toPublicUserReferenceDto) });
  } catch (err) {
    next(err);
  }
}

export async function getFollowing(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const userId = req.params.userId;
    const user = await User.findById(userId).select('following').populate(
      'following',
      'name username avatar bio',
    );
    if (!user) {
      res.status(404).json({
        error: { code: 'NOT_FOUND', message: 'User not found.' },
      });
      return;
    }
    res.json({ users: user.following.map(toPublicUserReferenceDto) });
  } catch (err) {
    next(err);
  }
}
