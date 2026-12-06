import type { Response, NextFunction } from 'express';
import { z } from 'zod';
import type { AuthenticatedRequest } from '../../middleware/auth.middleware.js';
import { withResolvedCatalogTitle } from '../catalog/title-identity.http.js';
import { ProviderReview, type IProviderReview } from './provider-review.model.js';
import { User } from '../users/user.model.js';
import {
  toPublicReviewAuthorDto,
  type PublicReviewAuthorSource,
} from './review.dto.js';

const reviewSchema = z.object({
  identity: z.unknown().refine((value) => value !== undefined),
  verdict: z.string().trim().min(1).max(80),
  rating: z.coerce.number().min(0.5).max(5),
  body: z.string().max(5000).optional().default(''),
  containsSpoilers: z.boolean().optional().default(false),
}).strict();

export async function getMyProviderReviews(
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
    const reviews = await ProviderReview.find({ uid }).sort({ createdAt: -1 });
    res.json({ reviews: reviews.map(toOwnReviewDto) });
  } catch (error) {
    next(error);
  }
}

export async function getProviderTitleReviews(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await withResolvedCatalogTitle(req.query.identity, res, next, async (_identity, title) => {
    const reviews = await ProviderReview.find({
      canonicalTitleId: title.canonicalTitleId,
    }).sort({ createdAt: -1 });
    const publicReviews = await Promise.all(
      reviews.map(async (review) => {
        const user = await User.findOne({ uid: review.uid })
          .select('name username avatar email')
          .lean();
        return toPublicReviewDtoV2(review, user);
      }),
    );
    res.json({
      canonicalTitleId: title.canonicalTitleId,
      reviews: publicReviews,
    });
  });
}

export async function upsertProviderReview(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const uid = req.user?.uid;
  if (!uid) {
    respondUnauthorized(res);
    return;
  }

  const parsed = reviewSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({
      error: {
        code: 'VALIDATION_ERROR',
        message: 'A valid title identity, verdict, and rating are required.',
      },
    });
    return;
  }

  await withResolvedCatalogTitle(
    parsed.data.identity,
    res,
    next,
    async (identity, title) => {
      const review = await ProviderReview.findOneAndUpdate(
        { uid, canonicalTitleId: title.canonicalTitleId },
        {
          $set: {
            verdict: parsed.data.verdict,
            rating: parsed.data.rating,
            body: parsed.data.body,
            containsSpoilers: parsed.data.containsSpoilers,
          },
          $setOnInsert: {
            identity,
          },
        },
        { upsert: true, new: true, setDefaultsOnInsert: true, runValidators: true },
      );
      const user = await User.findOne({ uid })
        .select('name username avatar email')
        .lean();
      res.json({ review: toPublicReviewDtoV2(review, user) });
    },
  );
}

export async function deleteProviderReview(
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
      await ProviderReview.findOneAndDelete({
        uid,
        canonicalTitleId: title.canonicalTitleId,
      });
      res.json({ success: true, canonicalTitleId: title.canonicalTitleId });
    },
  );
}

function toOwnReviewDto(review: IProviderReview) {
  return {
    canonicalTitleId: review.canonicalTitleId,
    identity: review.identity,
    verdict: review.verdict,
    rating: review.rating,
    body: review.body,
    containsSpoilers: review.containsSpoilers,
    createdAt: review.createdAt,
  };
}

function toPublicReviewDtoV2(
  review: IProviderReview,
  user?: PublicReviewAuthorSource | null,
) {
  return {
    canonicalTitleId: review.canonicalTitleId,
    identity: review.identity,
    verdict: review.verdict,
    rating: review.rating,
    body: review.body,
    containsSpoilers: review.containsSpoilers,
    createdAt: review.createdAt,
    author: toPublicReviewAuthorDto(user),
  };
}

function respondUnauthorized(res: Response): void {
  res.status(401).json({
    error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
  });
}
