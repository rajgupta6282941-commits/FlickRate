import type { Response, NextFunction } from 'express';
import { z } from 'zod';
import type { AuthenticatedRequest } from '../../middleware/auth.middleware.js';
import { withResolvedCatalogTitle } from '../catalog/title-identity.http.js';
import { ProviderWatchlistItem } from './provider-watchlist.model.js';

const watchlistItemSchema = z.object({
  identity: z.unknown().refine((value) => value !== undefined),
}).strict();

export async function getMyProviderWatchlist(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const uid = req.user?.uid;
  if (!uid) {
    respondUnauthorized(res);
    return;
  }

  try {
    const items = await ProviderWatchlistItem.find({ uid }).sort({ addedAt: -1 });
    res.json({
      items: items.map((item) => ({
        canonicalTitleId: item.canonicalTitleId,
        identity: item.identity,
        addedAt: item.addedAt,
      })),
    });
  } catch (error) {
    next(error);
  }
}

export async function addProviderWatchlistItem(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const uid = req.user?.uid;
  if (!uid) {
    respondUnauthorized(res);
    return;
  }

  const parsed = watchlistItemSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({
      error: {
        code: 'VALIDATION_ERROR',
        message: 'A valid title identity is required.',
      },
    });
    return;
  }

  await withResolvedCatalogTitle(
    parsed.data.identity,
    res,
    next,
    async (identity, title) => {
      const item = await ProviderWatchlistItem.findOneAndUpdate(
        { uid, canonicalTitleId: title.canonicalTitleId },
        {
          $setOnInsert: {
            identity,
            addedAt: new Date(),
          },
        },
        { upsert: true, new: true, setDefaultsOnInsert: true },
      );
      if (!item) {
        throw new Error('The provider watchlist item could not be saved.');
      }
      res.json({
        item: {
          canonicalTitleId: item.canonicalTitleId,
          identity: item.identity,
          addedAt: item.addedAt,
        },
      });
    },
  );
}

export async function removeProviderWatchlistItem(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const uid = req.user?.uid;
  if (!uid) {
    respondUnauthorized(res);
    return;
  }

  await withResolvedCatalogTitle(
    req.query.identity,
    res,
    next,
    async (_identity, title) => {
      await ProviderWatchlistItem.findOneAndDelete({
        uid,
        canonicalTitleId: title.canonicalTitleId,
      });
      res.json({
        success: true,
        canonicalTitleId: title.canonicalTitleId,
      });
    },
  );
}

function respondUnauthorized(res: Response): void {
  res.status(401).json({
    error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
  });
}
