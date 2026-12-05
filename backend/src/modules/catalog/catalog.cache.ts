const cache = new Map<string, { data: unknown; expiresAt: number }>();
const DEFAULT_TTL_MS = 5 * 60 * 1000;

export function getCached<T>(key: string): T | null {
  const item = cache.get(key);
  if (!item) return null;
  if (item.expiresAt < Date.now()) {
    cache.delete(key);
    return null;
  }
  return item.data as T;
}

export function setCache(
  key: string,
  data: unknown,
  ttlMs = DEFAULT_TTL_MS,
): void {
  cache.set(key, { data, expiresAt: Date.now() + ttlMs });
}
