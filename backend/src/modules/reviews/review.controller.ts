import { Request, Response, NextFunction } from 'express';
import { Review } from './review.model.js';
import { User } from '../users/user.model.js';
import { AuthenticatedRequest } from '../../middleware/auth.middleware.js';

export async function getMyReviews(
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
    const reviews = await Review.find({ uid }).sort({ createdAt: -1 });
    res.json({ reviews });
  } catch (err) {
    next(err);
  }
}

export async function getTitleReviews(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const titleId = Number(req.params.titleId);
    if (!titleId) {
      res.status(400).json({
        error: { code: 'VALIDATION_ERROR', message: 'titleId is required.' },
      });
      return;
    }
    const reviews = await Review.find({ titleId }).sort({ createdAt: -1 });
    const enriched = await Promise.all(
      reviews.map(async (r) => {
        try {
          const user = await User.findOne({ uid: r.uid }).select('name username avatar email').lean();
          
          const authorUsername = (user?.username && user.username !== 'cinephile' && user.username !== 'user')
            ? user.username 
            : (user?.email ? user.email.split('@')[0] : (r.username && r.username !== 'cinephile' ? r.username : r.uid.substring(0, 8)));
          
          const authorName = (user?.name && user.name !== 'Cinephile' && user.name !== 'Movie Enthusiast' && user.name !== 'Film Fanatic' && !user.name.startsWith('User_'))
            ? user.name
            : authorUsername;

          const authorAvatar = user?.avatar || '';

          return {
            ...r.toObject(),
            author: {
              name: authorName,
              username: authorUsername,
              avatar: authorAvatar,
            },
          };
        } catch (_) {
          return {
            ...r.toObject(),
            author: {
              name: r.name || r.uid.substring(0, 8),
              username: r.username || r.uid.substring(0, 8),
              avatar: '',
            },
          };
        }
      }),
    );
    res.json({ reviews: enriched });
  } catch (err) {
    next(err);
  }
}

export async function getReviewsByUsername(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const rawUsername = (req.params.username || '') as string;
    const username = rawUsername.toLowerCase().replace('@', '');
    const user = await User.findOne({ username });
    if (!user) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }
    const reviews = await Review.find({ uid: user.uid }).sort({ createdAt: -1 });
    res.json({ reviews });
  } catch (err) {
    next(err);
  }
}

export async function upsertReview(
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
    const { titleId, verdict, rating, body, containsSpoilers, createdAt, name, username } =
      req.body;
    if (!titleId || !verdict || rating === undefined) {
      res.status(400).json({
        error: {
          code: 'VALIDATION_ERROR',
          message: 'titleId, verdict, and rating are required.',
        },
      });
      return;
    }

    const cleanUsername = username ? username.trim().replace('@', '') : undefined;
    if (cleanUsername) {
      const existingWithUsername = await User.findOne({
        username: new RegExp(`^${cleanUsername}$`, 'i'),
        uid: { $ne: uid },
      });
      if (existingWithUsername) {
        res.status(400).json({
          error: {
            code: 'USERNAME_TAKEN',
            message: 'Username is already taken by another user.',
          },
        });
        return;
      }
    }

    const existingUser = await User.findOne({ uid });
    let resolvedName = name;
    let resolvedUsername = cleanUsername;

    if (!existingUser) {
      const email = (req.headers['x-firebase-email'] as string) || `${uid}@flickrate.local`;
      resolvedUsername = cleanUsername || `${email.split('@')[0]}`;
      resolvedName = (name && name !== 'Cinephile' && name !== 'Movie Enthusiast' && name !== 'Film Fanatic') ? name : resolvedUsername;
      await User.create({
        uid,
        email,
        name: resolvedName,
        username: resolvedUsername,
      });
    } else {
      resolvedUsername = cleanUsername || existingUser.username;
      resolvedName = (name && name !== 'Cinephile' && name !== 'Movie Enthusiast' && name !== 'Film Fanatic') ? name : (existingUser.name && existingUser.name !== 'Cinephile' && existingUser.name !== 'Movie Enthusiast' && existingUser.name !== 'Film Fanatic' ? existingUser.name : resolvedUsername);
      
      const updateFields: Record<string, any> = {};
      if (name && name !== 'Cinephile' && name !== 'Movie Enthusiast' && name !== 'Film Fanatic') {
        updateFields.name = name;
      }
      if (cleanUsername) {
        updateFields.username = cleanUsername;
      }
      if (Object.keys(updateFields).length > 0) {
        await User.findOneAndUpdate({ uid }, { $set: updateFields });
      }
    }

    const review = await Review.findOneAndUpdate(
      { uid, titleId: Number(titleId) },
      {
        $set: {
          verdict,
          rating: Number(rating),
          body: body || '',
          containsSpoilers: Boolean(containsSpoilers),
          name: resolvedName,
          username: resolvedUsername,
          createdAt: createdAt ? new Date(createdAt) : new Date(),
        },
      },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    res.json({ review });
  } catch (err) {
    next(err);
  }
}

export async function deleteReview(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.user?.uid;
    const titleId = Number(req.params.titleId);
    if (!uid) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    await Review.findOneAndDelete({ uid, titleId });
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
}
