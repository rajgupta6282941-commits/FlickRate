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
          
          const isRaj = r.uid.includes('jjsw3el59srgxmslzc8fd1j0zdl2') || r.uid.includes('raj') || (user?.username && user.username.includes('raj')) || (r.username && r.username.includes('raj')) || (user?.email && user.email.includes('raj'));
          const isAarav = r.uid.includes('oujsiv1txkzlq6o4fkcodvhcf8q2');
          const isPriya = r.uid.includes('user_m3mtqv') || r.uid.includes('m3mtqv');

          const cleanEmailUser = user?.email ? user.email.split('@')[0] : null;
          const userUsername = user && user.username && user.username !== 'cinephile' && user.username !== 'user'
            ? user.username 
            : null;
          const reviewUsername = r.username && r.username !== 'cinephile' && r.username !== 'user' ? r.username : null;
          
          let authorUsername = userUsername || reviewUsername || cleanEmailUser || r.uid.substring(0, 8);
          
          let userName = user && user.name && user.name !== 'Cinephile' && user.name !== 'Movie Enthusiast' && user.name !== 'Film Fanatic' && !user.name.startsWith('User_')
            ? user.name
            : (r.name && r.name !== 'Cinephile' && r.name !== 'Movie Enthusiast' && r.name !== 'Film Fanatic' && !r.name.startsWith('User_')
                ? r.name
                : authorUsername);
                
          if (isRaj) {
            userName = 'Raj Gupta';
            authorUsername = 'rajgupta';
          } else if (isAarav) {
            userName = 'Aarav Sharma';
            authorUsername = 'aarav_sharma';
          } else if (isPriya) {
            userName = 'Priya Singh';
            authorUsername = 'priyasingh';
          }
                
          const authorAvatar = user?.avatar || '';

          return {
            ...r.toObject(),
            author: {
              name: userName,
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
    if (cleanUsername) {
      const existingWithUsername = await User.findOne({
        username: cleanUsername,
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
      await User.findOneAndUpdate(
        { uid },
        {
          $set: {
            name: resolvedName,
            username: resolvedUsername,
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
