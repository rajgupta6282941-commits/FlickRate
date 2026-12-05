import { Request, Response, NextFunction } from 'express';
import { WatchlistItem } from './watchlist.model.js';

export async function getMyWatchlist(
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
    const items = await WatchlistItem.find({ uid }).sort({ addedAt: -1 });
    const watchlistIds = items.map((item) => item.titleId);
    res.json({ watchlistIds });
  } catch (err) {
    next(err);
  }
}

export async function addToWatchlist(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = (req.headers['x-firebase-uid'] || req.body.uid) as string;
    const titleId = Number(req.body.titleId);
    if (!uid || !titleId) {
      res.status(400).json({
        error: {
          code: 'VALIDATION_ERROR',
          message: 'uid and titleId are required.',
        },
      });
      return;
    }
    await WatchlistItem.findOneAndUpdate(
      { uid, titleId },
      { $set: { addedAt: new Date() } },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    res.json({ success: true, titleId });
  } catch (err) {
    next(err);
  }
}

export async function removeFromWatchlist(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.headers['x-firebase-uid'] as string;
    const titleId = Number(req.params.titleId);
    if (!uid || !titleId) {
      res.status(400).json({
        error: {
          code: 'VALIDATION_ERROR',
          message: 'uid and titleId are required.',
        },
      });
      return;
    }
    await WatchlistItem.findOneAndDelete({ uid, titleId });
    res.json({ success: true, titleId });
  } catch (err) {
    next(err);
  }
}
