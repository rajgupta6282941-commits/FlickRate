import { Request, Response, NextFunction } from 'express';
import { randomUUID } from 'crypto';
import { CustomListModel } from './list.model.js';
import { AuthenticatedRequest } from '../../middleware/auth.middleware.js';

export async function getMyLists(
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
    const lists = await CustomListModel.find({ uid }).sort({ createdAt: -1 });
    res.json({
      lists: lists.map((l) => ({
        id: l.listId,
        title: l.title,
        description: l.description,
        movieIds: l.movieIds,
      })),
    });
  } catch (err) {
    next(err);
  }
}

export async function upsertList(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.user?.uid;
    const { id, title, description, movieIds } = req.body;
    if (!uid || !title) {
      res.status(400).json({
        error: {
          code: 'VALIDATION_ERROR',
          message: 'uid and title are required.',
        },
      });
      return;
    }
    const listId = id || randomUUID();
    const list = await CustomListModel.findOneAndUpdate(
      { uid, listId },
      {
        $set: {
          title,
          description: description || '',
          movieIds: movieIds || [],
        },
      },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    res.json({
      list: {
        id: list.listId,
        title: list.title,
        description: list.description,
        movieIds: list.movieIds,
      },
    });
  } catch (err) {
    next(err);
  }
}

export async function deleteList(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const uid = req.user?.uid;
    const listId = req.params.id;
    if (!uid || !listId) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Authentication required.' },
      });
      return;
    }
    await CustomListModel.findOneAndDelete({ uid, listId });
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
}
