import { Request, Response, NextFunction } from 'express';
import { Review } from './review.model.js';
import { User } from '../users/user.model.js';

export async function getMyReviews(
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
          const cleanEmailUser = user?.email ? user.email.split('@')[0] : null;
          const authorUsername = user && user.username && user.username !== 'cinephile' && user.username !== 'user'
            ? user.username 
            : (cleanEmailUser || r.uid.substring(0, 8));
          
          const rawName = user?.name;
          const isRawUid = !rawName || rawName === 'Cinephile' || rawName === 'Movie Enthusiast' || rawName === 'Film Fanatic' || rawName.length > 25 || rawName.includes('_');
          const authorName = isRawUid ? authorUsername : rawName;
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
              name: r.uid.substring(0, 8),
              username: r.uid.length > 6 ? r.uid.substring(0, 8) : 'user',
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

    const cleanUsername = username ? username.toLowerCase().replace('@', '') : undefined;
    const existingUser = await User.findOne({ uid });
    if (!existingUser) {
      const email = (req.headers['x-firebase-email'] as string) || `${uid}@flickrate.local`;
      const generatedUsername = cleanUsername || `${email.split('@')[0]}_${Math.floor(Math.random() * 9000 + 1000)}`;
      await User.create({
        uid,
        email,
        name: name || 'Film Fanatic',
        username: generatedUsername,
      });
    } else if (name || cleanUsername) {
      await User.findOneAndUpdate(
        { uid },
        {
          $set: {
            ...(name ? { name } : {}),
            ...(cleanUsername ? { username: cleanUsername } : {}),
          },
        },
      );
    }

    const review = await Review.findOneAndUpdate(
      { uid, titleId: Number(titleId) },
      {
        $set: {
          verdict,
          rating: Number(rating),
          body: body || '',
          containsSpoilers: Boolean(containsSpoilers),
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
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.headers['x-firebase-uid'] as string;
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
