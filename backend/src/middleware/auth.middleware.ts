import { Request, Response, NextFunction } from 'express';
import { firebaseAdmin } from '../config/firebase.js';
import { env } from '../config/env.js';

export interface AuthenticatedRequest extends Request {
  user?: { uid: string; email?: string };
}

export async function requireAuth(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Missing or malformed Authorization header.' },
      });
      return;
    }

    const token = authHeader.split('Bearer ')[1];
    if (!token) {
      res.status(401).json({
        error: { code: 'UNAUTHORIZED', message: 'Missing Firebase ID token.' },
      });
      return;
    }

    if (env.NODE_ENV === 'test' && token.startsWith('mock_token_')) {
      const mockUid = token.replace('mock_token_', '');
      req.user = { uid: mockUid };
      next();
      return;
    }

    const decodedToken = await firebaseAdmin.verifyIdToken(token);
    req.user = {
      uid: decodedToken.uid,
      email: typeof decodedToken.email === 'string' ? decodedToken.email : undefined,
    };
    next();
  } catch (err) {
    res.status(401).json({
      error: { code: 'UNAUTHORIZED', message: 'Invalid or expired Firebase ID token.' },
    });
  }
}
