import { getCached, setCache } from './catalog.cache.js';

const FRAME_XTV_BASE_URL = 'https://api.framextv.tech';

export async function fetchFrameXtvHome(): Promise<Record<string, any>> {
  const cacheKey = 'framextv_home';
  const cached = getCached<Record<string, any>>(cacheKey);
  if (cached) return cached;

  const res = await fetch(`${FRAME_XTV_BASE_URL}/api/home`, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(8_000),
  });
  if (!res.ok) throw new Error(`FrameXTV home failed: ${res.status}`);
  const data = (await res.json()) as Record<string, any>;
  setCache(cacheKey, data);
  return data;
}

export async function fetchFrameXtvSearch(
  query: string,
): Promise<Record<string, any>> {
  const cacheKey = `framextv_search_${query}`;
  const cached = getCached<Record<string, any>>(cacheKey);
  if (cached) return cached;

  const url = new URL(`${FRAME_XTV_BASE_URL}/api/search`);
  url.searchParams.set('q', query);

  const res = await fetch(url, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(8_000),
  });
  if (!res.ok) throw new Error(`FrameXTV search failed: ${res.status}`);
  const data = (await res.json()) as Record<string, any>;
  setCache(cacheKey, data);
  return data;
}

export async function fetchFrameXtvDetails(
  id: string | number,
  type: string,
): Promise<Record<string, any>> {
  const cacheKey = `framextv_details_${type}_${id}`;
  const cached = getCached<Record<string, any>>(cacheKey);
  if (cached) return cached;

  const url = new URL(`${FRAME_XTV_BASE_URL}/api/details`);
  url.searchParams.set('id', String(id));
  url.searchParams.set('type', type);

  const res = await fetch(url, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(8_000),
  });
  if (!res.ok) throw new Error(`FrameXTV details failed: ${res.status}`);
  const data = (await res.json()) as Record<string, any>;
  setCache(cacheKey, data);
  return data;
}
