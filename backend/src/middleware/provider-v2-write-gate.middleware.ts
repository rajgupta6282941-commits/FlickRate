import type { NextFunction, Request, Response } from 'express';
import { env } from '../config/env.js';

export function areProviderV2WritesEnabled(environment: string): boolean {
  return environment !== 'production';
}

export function requireProviderV2Writes(
  _req: Request,
  res: Response,
  next: NextFunction,
): void {
  if (!areProviderV2WritesEnabled(env.NODE_ENV)) {
    res.status(503).json({
      error: {
        code: 'PROVIDER_V2_WRITES_DISABLED',
        message: 'Provider-aware writes are disabled until database readiness is confirmed.',
      },
    });
    return;
  }
  next();
}
