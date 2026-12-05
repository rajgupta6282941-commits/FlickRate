import { Request, Response, NextFunction } from 'express';
import {
  getHomeCatalog,
  searchCatalog,
  getCatalogDetails,
} from './catalog.service.js';

export async function handleHome(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const data = await getHomeCatalog();
    res.json(data);
  } catch (err) {
    next(err);
  }
}

export async function handleSearch(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const query = (req.query.q || req.query.query || '') as string;
    if (!query.trim()) {
      res.status(400).json({
        error: {
          code: 'VALIDATION_ERROR',
          message: 'Search query is required.',
        },
      });
      return;
    }
    const data = await searchCatalog(query.trim());
    res.json(data);
  } catch (err) {
    next(err);
  }
}

export async function handleDetails(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const id = (req.params.id || req.query.id) as string;
    const type = (req.query.type || 'movie') as string;
    if (!id) {
      res.status(400).json({
        error: { code: 'VALIDATION_ERROR', message: 'ID is required.' },
      });
      return;
    }
    const data = await getCatalogDetails(id, type);
    res.json(data);
  } catch (err) {
    next(err);
  }
}
