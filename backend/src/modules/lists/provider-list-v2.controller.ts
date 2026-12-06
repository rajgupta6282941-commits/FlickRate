import { randomUUID } from 'node:crypto';
import type { Response, NextFunction } from 'express';
import { z } from 'zod';
import type { AuthenticatedRequest } from '../../middleware/auth.middleware.js';
import { resolveCatalogTitleIdentity } from '../catalog/catalog-identity.service.js';
import { respondTitleIdentityError } from '../catalog/title-identity.http.js';
import { ProviderList, type IProviderListItem } from './provider-list.model.js';

const providerListSchema = z.object({
  id: z.string().trim().min(1).max(100).optional(),
  title: z.string().trim().min(1).max(100),
  description: z.string().max(500).optional().default(''),
  items: z.array(z.unknown()).max(500).optional().default([]),
}).strict();

export async function getMyProviderLists(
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
    const lists = await ProviderList.find({ uid }).sort({ createdAt: -1 });
    res.json({ lists: lists.map(toProviderListDto) });
  } catch (error) {
    next(error);
  }
}

export async function getProviderList(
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
    const list = await ProviderList.findOne({
      uid,
      listId: req.params.id,
    });
    if (!list) {
      res.status(404).json({
        error: { code: 'NOT_FOUND', message: 'List not found.' },
      });
      return;
    }
    res.json({ list: toProviderListDto(list) });
  } catch (error) {
    next(error);
  }
}

export async function upsertProviderList(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const uid = req.user?.uid;
  if (!uid) {
    respondUnauthorized(res);
    return;
  }

  const parsed = providerListSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({
      error: {
        code: 'VALIDATION_ERROR',
        message: 'A title and up to 500 valid title identities are required.',
      },
    });
    return;
  }

  let items: IProviderListItem[];
  try {
    items = await Promise.all(
      parsed.data.items.map(async (value) => {
        const { identity, catalogTitle } =
          await resolveCatalogTitleIdentity(value);
        return {
          canonicalTitleId: catalogTitle.canonicalTitleId,
          identity,
        };
      }),
    );
  } catch (error) {
    respondTitleIdentityError(error, res, next);
    return;
  }

  try {
    const listId = parsed.data.id ?? randomUUID();
    const list = await ProviderList.findOneAndUpdate(
      { uid, listId },
      {
        $set: {
          title: parsed.data.title,
          description: parsed.data.description,
          items,
        },
      },
      { upsert: true, new: true, setDefaultsOnInsert: true, runValidators: true },
    );
    if (!list) {
      throw new Error('The provider list could not be saved.');
    }
    res.json({ list: toProviderListDto(list) });
  } catch (error) {
    next(error);
  }
}

export async function deleteProviderList(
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
    await ProviderList.findOneAndDelete({ uid, listId: req.params.id });
    res.json({ success: true });
  } catch (error) {
    next(error);
  }
}

function toProviderListDto(list: InstanceType<typeof ProviderList>) {
  return {
    id: list.listId,
    title: list.title,
    description: list.description,
    items: list.items.map((item) => ({
      canonicalTitleId: item.canonicalTitleId,
      identity: item.identity,
    })),
  };
}

function respondUnauthorized(res: Response): void {
  res.status(401).json({
    error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
  });
}
