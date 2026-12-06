import type { Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import {
  CatalogTitleIdentityConflictError,
  registerCatalogTitleIdentity,
} from './catalog-identity.service.js';
import {
  respondTitleIdentityError,
  withResolvedCatalogTitle,
} from './title-identity.http.js';
import {
  browseProviderCatalog,
  getProviderCatalogDetails,
  getProviderCatalogHome,
  ProviderDetailsUnavailableError,
  searchProviderCatalog,
  toPublicTitleIdentity,
} from './provider-catalog-v2.service.js';
import {
  parseTitleIdentity,
  TitleIdentityValidationError,
  type TitleMediaType,
} from './title-identity.js';

const catalogSearchSchema = z.object({
  q: z.string().trim().min(1).max(100),
  page: z.coerce.number().int().min(1).max(500).default(1),
});
const catalogPageSchema = z.object({
  page: z.coerce.number().int().min(1).max(500).default(1),
});

export async function getCatalogHomeV2(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    res.json(await getProviderCatalogHome());
  } catch (error) {
    next(error);
  }
}

export async function getTrendingMoviesV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await browseCatalogV2('movie', 'trending', req, res, next);
}

export async function getTrendingTvV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await browseCatalogV2('tv', 'trending', req, res, next);
}

export async function getPopularMoviesV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await browseCatalogV2('movie', 'popular', req, res, next);
}

export async function getPopularTvV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await browseCatalogV2('tv', 'popular', req, res, next);
}

export async function searchMoviesV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await searchCatalogV2('movie', req, res, next);
}

export async function searchTvV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await searchCatalogV2('tv', req, res, next);
}

export async function getCatalogTitleV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  await withResolvedCatalogTitle(req.query.identity, res, next, async (identity, title) => {
    res.json({
      canonicalTitleId: title.canonicalTitleId,
      identity,
      aliases: title.aliases.map(toPublicTitleIdentity),
    });
  });
}

export async function getCatalogDetailsV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  let identity;
  try {
    identity = parseTitleIdentity(req.query.identity);
  } catch (error) {
    respondTitleIdentityError(error, res, next);
    return;
  }

  try {
    const result = await getProviderCatalogDetails(identity);
    res.json({
      ...(result.canonicalTitleId
        ? { canonicalTitleId: result.canonicalTitleId }
        : {}),
      identity,
      ...(result.aliases ? { aliases: result.aliases } : {}),
      details: result.details,
      source: result.source,
    });
  } catch (error) {
    if (error instanceof ProviderDetailsUnavailableError) {
      res.status(502).json({
        error: {
          code: 'PROVIDER_DETAILS_UNAVAILABLE',
          message: error.message,
        },
      });
      return;
    }
    next(error);
  }
}

export async function registerCatalogIdentityV2(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const { identity, catalogTitle } =
      await registerCatalogTitleIdentity(req.body?.identity);
    res.status(201).json({
      canonicalTitleId: catalogTitle.canonicalTitleId,
      identity,
      aliases: catalogTitle.aliases.map(toPublicTitleIdentity),
    });
  } catch (error) {
    respondTitleIdentityError(error, res, next);
  }
}

async function searchCatalogV2(
  mediaType: TitleMediaType,
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const parsed = catalogSearchSchema.safeParse(req.query);
  if (!parsed.success) {
    res.status(400).json({
      error: {
        code: 'VALIDATION_ERROR',
        message: 'A search query of up to 100 characters is required.',
      },
    });
    return;
  }

  try {
    res.json(await searchProviderCatalog(
      parsed.data.q,
      mediaType,
      parsed.data.page,
    ));
  } catch (error) {
    if (
      error instanceof CatalogTitleIdentityConflictError ||
      error instanceof TitleIdentityValidationError
    ) {
      respondTitleIdentityError(error, res, next);
      return;
    }
    next(error);
  }
}

async function browseCatalogV2(
  mediaType: TitleMediaType,
  kind: 'trending' | 'popular',
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const parsed = catalogPageSchema.safeParse(req.query);
  if (!parsed.success) {
    res.status(400).json({
      error: {
        code: 'VALIDATION_ERROR',
        message: 'Page must be an integer between 1 and 500.',
      },
    });
    return;
  }
  try {
    res.json(await browseProviderCatalog(mediaType, kind, parsed.data.page));
  } catch (error) {
    next(error);
  }
}
