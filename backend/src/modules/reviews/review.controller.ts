import { Request, Response, NextFunction } from 'express';
import { randomUUID } from 'node:crypto';
import { Review } from './review.model.js';
import { User } from '../users/user.model.js';
import { AuthenticatedRequest } from '../../middleware/auth.middleware.js';
import { toPublicReviewDto } from './review.dto.js';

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
      reviews.map(async (review) => {
        const user = await User.findOne({ uid: review.uid })
          .select('name username avatar email')
          .lean();
        return toPublicReviewDto(review, user);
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
    const user = await User.findOne({ username })
      .select('uid name username avatar email')
      .lean();
    if (!user) {
      res
        .status(404)
        .json({ error: { code: 'NOT_FOUND', message: 'User not found.' } });
      return;
    }
    const reviews = await Review.find({ uid: user.uid }).sort({ createdAt: -1 });
    res.json({
      reviews: reviews.map((review) => toPublicReviewDto(review, user)),
    });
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
    const verifiedEmail = req.user?.email;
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

    const requestedUsername = username ? username.trim().replace('@', '') : undefined;
    const emailLocalPart = verifiedEmail?.split('@')[0]?.trim().toLowerCase();
    const cleanUsername =
      requestedUsername &&
      requestedUsername.includes('@') === false &&
      requestedUsername.toLowerCase() !== emailLocalPart &&
      !['cinephile', 'user', 'movie_fan'].includes(requestedUsername.toLowerCase())
        ? requestedUsername
        : undefined;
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
      const email = verifiedEmail || `${uid}@flickrate.local`;
      resolvedUsername = cleanUsername || `movie_fan_${randomUUID().slice(0, 8)}`;
      resolvedName =
        name &&
        !['Cinephile', 'Movie Enthusiast', 'Film Fanatic'].includes(name) &&
        !name.includes('@')
          ? name
          : 'Movie Enthusiast';
      await User.create({
        uid,
        email,
        name: resolvedName,
        username: resolvedUsername,
      });
    } else {
      resolvedUsername = cleanUsername || existingUser.username;
      resolvedName =
        name &&
        !['Cinephile', 'Movie Enthusiast', 'Film Fanatic'].includes(name) &&
        !name.includes('@')
          ? name
          : existingUser.name &&
              !['Cinephile', 'Movie Enthusiast', 'Film Fanatic'].includes(
                existingUser.name,
              ) &&
              !existingUser.name.includes('@')
            ? existingUser.name
            : resolvedUsername;
      
      const updateFields: Record<string, any> = {};
      if (
        name &&
        !['Cinephile', 'Movie Enthusiast', 'Film Fanatic'].includes(name) &&
        !name.includes('@')
      ) {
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
