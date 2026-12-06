import { fetchFrameXtvDetails, fetchFrameXtvHome, fetchFrameXtvSearch } from './framextv.service.js';
import type {
  ICatalogTitle,
  ICatalogTitleAlias,
} from './catalog-title.model.js';
import {
  createTitleIdentity,
  serializeTitleIdentity,
  TitleIdentityValidationError,
  type CanonicalTitleIdentity,
  type TitleMediaType,
  type TitleProvider,
} from './title-identity.js';
import { findCatalogTitleByAlias } from './catalog-identity.service.js';
import { tmdbGet } from '../../services/tmdb.service.js';

export class ProviderDetailsUnavailableError extends Error {
  constructor() {
    super('Details are currently unavailable for this provider identity.');
    this.name = 'ProviderDetailsUnavailableError';
  }
}

export interface ProviderCatalogItem {
  id: string;
  identity: CanonicalTitleIdentity;
  title: string;
  overview: string;
  releaseDate: string;
  posterPath: string | null;
  backdropPath: string | null;
  rating: number;
  genres: string[];
  mediaType: TitleMediaType;
}

export interface ProviderCatalogPage {
  source: TitleProvider;
  page: number;
  totalPages: number;
  totalResults: number;
  results: ProviderCatalogItem[];
}

export interface ProviderCatalogDetails {
  details: ProviderCatalogItem & {
    providerData: Record<string, unknown>;
  };
  source: 'framextv' | 'tmdb' | 'tmdb_verified_fallback';
  canonicalTitleId?: string;
  aliases?: ReturnType<typeof toPublicTitleIdentity>[];
}

const HOME_RAILS = [
  { key: 'trending_movies', mediaType: 'movie' },
  { key: 'trending_tv', mediaType: 'tv' },
  { key: 'popular_movies', mediaType: 'movie' },
  { key: 'popular_tv', mediaType: 'tv' },
] as const;

export async function searchProviderCatalog(
  query: string,
  mediaType: TitleMediaType,
  page: number,
): Promise<ProviderCatalogPage> {
  if (page === 1) {
    try {
      const framextvData = await fetchFrameXtvSearch(query);
      const results = normalizeResults(framextvData.results, 'framextv', mediaType);
      if (results.length > 0) {
        return createPage(results, 'framextv', page, framextvData);
      }
    } catch {
      // TMDB is the configured fallback for FrameXTV transport and response failures.
    }
  }

  const tmdbData = await tmdbGet<Record<string, unknown>>(
    `/search/${mediaType}`,
    {
      query,
      page: String(page),
      include_adult: 'false',
      language: 'en-US',
    },
  );
  return createPage(
    normalizeResults(tmdbData.results, 'tmdb', mediaType),
    'tmdb',
    page,
    tmdbData,
  );
}

export async function getProviderCatalogHome(): Promise<Record<string, unknown>> {
  let rails: Record<string, ProviderCatalogPage> = {};
  let source: 'framextv' | 'tmdb' | 'mixed' = 'tmdb';
  let hero: ProviderCatalogItem | null = null;
  try {
    const framextvData = await fetchFrameXtvHome();
    rails = normalizeHomeRails(framextvData);
    if (Object.keys(rails).length > 0) {
      const heroSource = asRecord(framextvData.hero);
      const heroType = resolveFrameXtvMediaType(heroSource);
      hero = heroSource && heroType
        ? normalizeResult(heroSource, 'framextv', heroType, true)
        : rails.trending_movies?.results[0] ?? null;
      source = 'framextv';
    }
  } catch {
    // TMDB is the configured fallback for FrameXTV transport and response failures.
  }

  const missingRails = HOME_RAILS.filter(({ key }) => !rails[key]);
  const tmdbRails = await Promise.all(missingRails.map(async ({ key, mediaType }) => {
    const kind = key.startsWith('trending_') ? 'trending' : 'popular';
    return [key, await fetchTmdbBrowse(mediaType, kind, 1)] as const;
  }));
  for (const [key, page] of tmdbRails) rails[key] = page;
  if (Object.values(rails).some((rail) => rail.source === 'framextv') &&
      Object.values(rails).some((rail) => rail.source === 'tmdb')) {
    source = 'mixed';
  } else if (Object.values(rails).every((rail) => rail.source === 'tmdb')) {
    source = 'tmdb';
  }
  hero ??= rails.trending_movies?.results[0] ?? null;
  return {
    source,
    hero,
    rails,
  };
}

export async function browseProviderCatalog(
  mediaType: TitleMediaType,
  kind: 'trending' | 'popular',
  page: number,
): Promise<ProviderCatalogPage> {
  if (page === 1) {
    try {
      const framextvData = await fetchFrameXtvHome();
      const railKey = `${kind}_${mediaType === 'movie' ? 'movies' : 'tv'}`;
      const railValue = asRecord(framextvData.rails)?.[railKey];
      const rail = asRecord(railValue);
      const results = normalizeResults(
        extractResults(railValue),
        'framextv',
        mediaType,
        true,
      );
      if (results.length > 0) {
        return createPage(results, 'framextv', page, rail ?? {});
      }
    } catch {
      // TMDB is the configured fallback for FrameXTV transport and response failures.
    }
  }
  return fetchTmdbBrowse(mediaType, kind, page);
}

export async function getProviderCatalogDetails(
  identity: CanonicalTitleIdentity,
): Promise<ProviderCatalogDetails> {
  if (identity.provider === 'tmdb') {
    const details = await fetchTmdbDetails(identity);
    return {
      details: normalizeDetails(details, identity, 'tmdb'),
      source: 'tmdb',
    };
  }

  try {
    const details = await fetchFrameXtvDetails(
      identity.providerId,
      identity.mediaType,
    );
    return {
      details: normalizeDetails(details, identity, 'framextv'),
      source: 'framextv',
    };
  } catch {
    let catalogTitle: ICatalogTitle | null;
    try {
      catalogTitle = await findCatalogTitleByAlias(identity);
    } catch {
      throw new ProviderDetailsUnavailableError();
    }
    const tmdbAlias = catalogTitle?.aliases.find(
      (alias) =>
        alias.provider === 'tmdb' &&
        alias.mediaType === identity.mediaType,
    );
    const mappingIsVerified = Boolean(
      catalogTitle?.aliases.some((alias) => alias.verifiedMapping),
    );

    if (!tmdbAlias || !mappingIsVerified) {
      throw new ProviderDetailsUnavailableError();
    }

    const details = await fetchTmdbDetails(tmdbAlias);
    return {
      details: normalizeDetails(details, tmdbAlias, 'tmdb'),
      source: 'tmdb_verified_fallback',
      canonicalTitleId: catalogTitle?.canonicalTitleId,
      aliases: catalogTitle?.aliases.map(toPublicTitleIdentity),
    };
  }
}

export function toPublicTitleIdentity(alias: ICatalogTitleAlias) {
  return {
    provider: alias.provider,
    providerId: alias.providerId,
    providerIdType: alias.providerIdType,
    mediaType: alias.mediaType,
  };
}

async function fetchTmdbBrowse(
  mediaType: TitleMediaType,
  kind: 'trending' | 'popular',
  page: number,
): Promise<ProviderCatalogPage> {
  const path = kind === 'trending'
    ? `/trending/${mediaType}/week`
    : mediaType === 'movie'
      ? '/movie/popular'
      : '/tv/popular';
  const data = await tmdbGet<Record<string, unknown>>(path, {
    language: 'en-US',
    page: String(page),
    ...(kind === 'popular' && mediaType === 'movie' ? { region: 'IN' } : {}),
  });
  return createPage(
    normalizeResults(data.results, 'tmdb', mediaType),
    'tmdb',
    page,
    data,
  );
}

async function fetchTmdbDetails(
  identity: Pick<CanonicalTitleIdentity, 'mediaType' | 'providerId'>,
): Promise<Record<string, unknown>> {
  if (!/^[0-9]+$/.test(identity.providerId)) {
    throw new ProviderDetailsUnavailableError();
  }
  const numericId = Number(identity.providerId);
  if (!Number.isSafeInteger(numericId) || numericId <= 0) {
    throw new ProviderDetailsUnavailableError();
  }

  return tmdbGet<Record<string, unknown>>(
    `/${identity.mediaType}/${encodeURIComponent(identity.providerId)}`,
    {
      append_to_response:
        'credits,videos,recommendations,similar,external_ids,keywords',
      language: 'en-US',
    },
  );
}

function normalizeHomeRails(
  framextvData: Record<string, unknown>,
): Record<string, ProviderCatalogPage> {
  const rawRails = asRecord(framextvData.rails);
  if (!rawRails) return {};

  const rails: Record<string, ProviderCatalogPage> = {};
  for (const { key, mediaType } of HOME_RAILS) {
    const rawRail = rawRails[key];
    const sourceRail = asRecord(rawRail);
    const results = normalizeResults(
      extractResults(rawRail),
      'framextv',
      mediaType,
      true,
    );
    if (results.length > 0) {
      rails[key] = createPage(results, 'framextv', 1, sourceRail ?? {});
    }
  }
  return rails;
}

function normalizeResults(
  value: unknown,
  provider: TitleProvider,
  requestedMediaType: TitleMediaType,
  allowRailMediaType = false,
): ProviderCatalogItem[] {
  if (!Array.isArray(value)) return [];

  const results: ProviderCatalogItem[] = [];
  const seen = new Set<string>();
  for (const entry of value) {
    const item = asRecord(entry);
    if (!item) continue;

    const frameMediaType = provider === 'framextv'
      ? resolveFrameXtvMediaType(item)
      : null;
    const hasFrameType = provider === 'framextv' &&
      [item.type, item.media_type].some(
        (value) => typeof value === 'string',
      );
    const mediaType = provider === 'tmdb'
      ? resolveTmdbMediaType(item, requestedMediaType)
      : frameMediaType ??
        (allowRailMediaType && !hasFrameType ? requestedMediaType : null);
    if (mediaType !== requestedMediaType) continue;

    try {
      const normalized = normalizeResult(
        item,
        provider,
        mediaType,
        allowRailMediaType,
      );
      if (!normalized) continue;
      const key = serializeTitleIdentity(normalized.identity);
      if (seen.has(key)) continue;
      seen.add(key);
      results.push(normalized);
    } catch (error) {
      if (!(error instanceof TitleIdentityValidationError)) throw error;
    }
  }
  return results;
}

function normalizeResult(
  item: Record<string, unknown>,
  provider: TitleProvider,
  mediaType: TitleMediaType,
  allowMissingFrameType = false,
): ProviderCatalogItem | null {
  if (provider === 'framextv' && !allowMissingFrameType &&
      resolveFrameXtvMediaType(item) !== mediaType) {
    return null;
  }
  const title = readString(item, ['title', 'name']);
  if (!title) return null;

  const identity = createTitleIdentity(provider, item.id, mediaType);
  return {
    id: identity.providerId,
    identity,
    title,
    overview: readString(item, ['overview', 'description']) ?? '',
    releaseDate: readString(
      item,
      ['release_date', 'first_air_date', 'releaseDate', 'year'],
    ) ?? '',
    posterPath: readString(item, [
      'poster_path',
      'poster',
      'image',
    ]),
    backdropPath: readString(item, ['backdrop_path', 'backdrop']),
    rating: readNumber(item, ['vote_average', 'rating']) ?? 0,
    genres: readGenres(item.genres),
    mediaType,
  };
}

function normalizeDetails(
  data: Record<string, unknown>,
  identity: CanonicalTitleIdentity,
  provider: TitleProvider,
): ProviderCatalogDetails['details'] {
  const identityId = identity.providerIdType === 'number'
    ? Number(identity.providerId)
    : identity.providerId;
  const normalized = normalizeResult(
    { ...data, id: data.id ?? identityId },
    provider,
    identity.mediaType,
    true,
  );
  if (!normalized) {
    throw new ProviderDetailsUnavailableError();
  }
  return {
    ...normalized,
    id: identity.providerId,
    identity,
    providerData: data,
  };
}

function createPage(
  results: ProviderCatalogItem[],
  source: TitleProvider,
  page: number,
  metadata: Record<string, unknown>,
): ProviderCatalogPage {
  return {
    source,
    page,
    totalPages: readNumber(metadata, ['total_pages', 'totalPages']) ?? 1,
    totalResults: readNumber(metadata, ['total_results', 'totalResults']) ??
      results.length,
    results,
  };
}

function resolveFrameXtvMediaType(
  item: Record<string, unknown> | null,
): TitleMediaType | null {
  if (!item) return null;
  const values = [item.type, item.media_type]
    .filter((value): value is string => typeof value === 'string')
    .map((value) => value.trim().toLowerCase());
  if (values.length === 0 || values.some((value) => value !== values[0])) {
    return null;
  }
  return values[0] === 'movie' || values[0] === 'tv' ? values[0] : null;
}

function resolveTmdbMediaType(
  item: Record<string, unknown>,
  requested: TitleMediaType,
): TitleMediaType | null {
  const value = item.media_type;
  if (typeof value !== 'string') return requested;
  return value === requested ? requested : null;
}

function extractResults(value: unknown): unknown {
  if (Array.isArray(value)) return value;
  const record = asRecord(value);
  return record && Array.isArray(record.results) ? record.results : null;
}

function asRecord(value: unknown): Record<string, unknown> | null {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

function readString(
  value: Record<string, unknown>,
  keys: string[],
): string | null {
  for (const key of keys) {
    const candidate = value[key];
    if (typeof candidate === 'string' && candidate.trim().length > 0) {
      return candidate;
    }
    if (typeof candidate === 'number' && Number.isFinite(candidate)) {
      return String(candidate);
    }
  }
  return null;
}

function readNumber(
  value: Record<string, unknown>,
  keys: string[],
): number | null {
  for (const key of keys) {
    const candidate = value[key];
    if (typeof candidate === 'number' && Number.isFinite(candidate)) {
      return candidate;
    }
  }
  return null;
}

function readGenres(value: unknown): string[] {
  if (!Array.isArray(value)) return [];
  return value.flatMap((genre) => {
    if (typeof genre === 'string') return [genre];
    const name = asRecord(genre)?.name;
    return typeof name === 'string' && name.trim() ? [name] : [];
  });
}
