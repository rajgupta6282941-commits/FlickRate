import type { NextFunction, Response } from 'express';
import {
  CatalogTitleNotFoundError,
  CatalogTitleIdentityConflictError,
  resolveCatalogTitleIdentity,
} from './catalog-identity.service.js';
import type { ICatalogTitle } from './catalog-title.model.js';
import {
  TitleIdentityValidationError,
  type CanonicalTitleIdentity,
} from './title-identity.js';

export async function withResolvedCatalogTitle(
  value: unknown,
  res: Response,
  next: NextFunction,
  handler: (
    identity: CanonicalTitleIdentity,
    catalogTitle: ICatalogTitle,
  ) => Promise<void>,
): Promise<void> {
  try {
    const { identity, catalogTitle } =
      await resolveCatalogTitleIdentity(value);
    await handler(identity, catalogTitle);
  } catch (error) {
    respondTitleIdentityError(error, res, next);
  }
}

export function respondTitleIdentityError(
  error: unknown,
  res: Response,
  next: NextFunction,
): void {
  if (error instanceof TitleIdentityValidationError) {
    res.status(400).json({
      error: {
        code: 'INVALID_TITLE_IDENTITY',
        message: error.message,
      },
    });
    return;
  }
  if (error instanceof CatalogTitleNotFoundError) {
    res.status(404).json({
      error: {
        code: 'TITLE_IDENTITY_NOT_FOUND',
        message: error.message,
      },
    });
    return;
  }
  if (error instanceof CatalogTitleIdentityConflictError) {
    res.status(409).json({
      error: {
        code: 'TITLE_IDENTITY_CONFLICT',
        message: error.message,
      },
    });
    return;
  }
  next(error);
}
