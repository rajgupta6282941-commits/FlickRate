import type { AddressInfo } from 'node:net';
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from 'vitest';
import { app } from './app.js';
import { CatalogTitle } from './modules/catalog/catalog-title.model.js';
import { linkVerifiedProviderAliases } from './modules/catalog/catalog-identity.service.js';
import { createTitleIdentity, serializeTitleIdentity } from './modules/catalog/title-identity.js';
import { areProviderV2WritesEnabled } from './middleware/provider-v2-write-gate.middleware.js';
import { ProviderReview } from './modules/reviews/provider-review.model.js';
import { Review } from './modules/reviews/review.model.js';
import { User } from './modules/users/user.model.js';
import { ProviderWatchlistItem } from './modules/watchlist/provider-watchlist.model.js';
import { ProviderList } from './modules/lists/provider-list.model.js';

const providerMocks = vi.hoisted(() => ({
  fetchFrameXtvDetails: vi.fn(),
  fetchFrameXtvHome: vi.fn(),
  fetchFrameXtvSearch: vi.fn(),
  tmdbGet: vi.fn(),
}));

vi.mock('./modules/catalog/framextv.service.js', () => ({
  fetchFrameXtvDetails: providerMocks.fetchFrameXtvDetails,
  fetchFrameXtvHome: providerMocks.fetchFrameXtvHome,
  fetchFrameXtvSearch: providerMocks.fetchFrameXtvSearch,
}));

vi.mock('./services/tmdb.service.js', () => {
  class TmdbUnavailableError extends Error {
    statusCode = 503;
  }
  class TmdbRequestError extends Error {
    statusCode: number;
    constructor(statusCode: number, message: string) {
      super(message);
      this.statusCode = statusCode;
    }
  }
  return {
    TmdbUnavailableError,
    TmdbRequestError,
    tmdbGet: providerMocks.tmdbGet,
  };
});

vi.mock('pino-http', () => ({
  default: () => (_request: unknown, _response: unknown, next: () => void) =>
    next(),
}));

function findQuery<T>(value: T) {
  const query = { exec: vi.fn().mockResolvedValue(value) };
  return {
    ...query,
    limit: vi.fn().mockReturnValue(query),
  };
}

function sortQuery<T>(value: T) {
  return { sort: vi.fn().mockResolvedValue(value) };
}

function userQuery(value: unknown) {
  return {
    select: vi.fn().mockReturnThis(),
    lean: vi.fn().mockResolvedValue(value),
  };
}

function makeTitle(
  canonicalTitleId: string,
  aliases: Array<{
    provider: 'framextv' | 'tmdb';
    providerId: string;
    providerIdType: 'string' | 'number';
    mediaType: 'movie' | 'tv';
    verifiedMapping?: {
      verificationMethod: string;
      verifiedBy: string;
      verifiedAt: Date;
      evidenceReference?: string;
    };
  }>,
) {
  return new CatalogTitle({ canonicalTitleId, aliases });
}

function identityQuery(identity: ReturnType<typeof createTitleIdentity>) {
  return encodeURIComponent(serializeTitleIdentity(identity));
}

let server: ReturnType<typeof app.listen>;
let baseUrl: string;

beforeAll(async () => {
  server = app.listen(0, '127.0.0.1');
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const address = server.address() as AddressInfo;
  baseUrl = `http://127.0.0.1:${address.port}`;
});

afterAll(async () => {
  await new Promise<void>((resolve, reject) => {
    server.close((error) => (error ? reject(error) : resolve()));
  });
});

afterEach(() => {
  vi.restoreAllMocks();
  providerMocks.fetchFrameXtvDetails.mockReset();
  providerMocks.fetchFrameXtvHome.mockReset();
  providerMocks.fetchFrameXtvSearch.mockReset();
  providerMocks.tmdbGet.mockReset();
});

async function request(
  path: string,
  options: {
    method?: string;
    body?: unknown;
    token?: string;
  } = {},
) {
  return fetch(`${baseUrl}${path}`, {
    method: options.method ?? 'GET',
    headers: {
      ...(options.body === undefined
        ? {}
        : { 'content-type': 'application/json' }),
      ...(options.token ? { authorization: `Bearer ${options.token}` } : {}),
    },
    ...(options.body === undefined
      ? {}
      : { body: JSON.stringify(options.body) }),
  });
}

describe('provider-aware API v2', () => {
  it('searches FrameXTV first and preserves numeric and string provider IDs', async () => {
    const numericIdentity = createTitleIdentity('framextv', 91, 'movie');
    const stringIdentity = createTitleIdentity('framextv', '91', 'movie');
    providerMocks.fetchFrameXtvSearch.mockResolvedValueOnce({
      results: [
        {
          id: 91,
          title: 'Numeric result',
          type: 'movie',
          tmdb_id: 91,
        },
        {
          id: '91',
          title: 'String result',
          type: 'movie',
          tmdb_id: 91,
        },
      ],
    });
    const find = vi.spyOn(CatalogTitle, 'find');
    const create = vi.spyOn(CatalogTitle, 'create');

    const response = await request('/api/v2/catalog/movies/search?q=sample');
    expect(response.status).toBe(200);
    await expect(response.json()).resolves.toMatchObject({
      source: 'framextv',
      results: [
        {
          identity: numericIdentity,
          id: '91',
          mediaType: 'movie',
          title: 'Numeric result',
        },
        {
          identity: stringIdentity,
          id: '91',
          mediaType: 'movie',
          title: 'String result',
        },
      ],
    });
    expect(providerMocks.fetchFrameXtvSearch).toHaveBeenCalledWith('sample');
    expect(providerMocks.tmdbGet).not.toHaveBeenCalled();
    expect(find).not.toHaveBeenCalled();
    expect(create).not.toHaveBeenCalled();
  });

  it('keeps repeated searches read-only and returns stable provider identities', async () => {
    const identity = createTitleIdentity('framextv', 'fx-22', 'tv');
    providerMocks.fetchFrameXtvSearch.mockResolvedValue({
      results: [{ id: 'fx-22', name: 'Existing result', media_type: 'tv' }],
    });
    const find = vi.spyOn(CatalogTitle, 'find');
    const create = vi.spyOn(CatalogTitle, 'create');

    const first = await request('/api/v2/catalog/tv/search?q=repeat');
    const second = await request('/api/v2/catalog/tv/search?q=repeat');

    expect(first.status).toBe(200);
    expect(second.status).toBe(200);
    await expect(first.json()).resolves.toMatchObject({
      source: 'framextv',
      results: [{ identity, title: 'Existing result' }],
    });
    await expect(second.json()).resolves.toMatchObject({
      source: 'framextv',
      results: [{ identity, title: 'Existing result' }],
    });
    expect(find).not.toHaveBeenCalled();
    expect(create).not.toHaveBeenCalled();
  });

  it('falls back to TMDB when FrameXTV fails or produces no usable results', async () => {
    const tmdbIdentity = createTitleIdentity('tmdb', 321, 'tv');
    providerMocks.fetchFrameXtvSearch
      .mockRejectedValueOnce(new Error('FrameXTV unavailable'))
      .mockResolvedValueOnce({ results: [] })
      .mockResolvedValueOnce({
        results: [
          { id: 'invalid-type', title: 'No type' },
          { id: 'invalid-title', type: 'movie', title: ' ' },
        ],
      });
    providerMocks.tmdbGet
      .mockResolvedValueOnce({
        results: [{ id: 321, name: 'TMDB series' }],
        page: 1,
      })
      .mockResolvedValueOnce({ results: [], page: 1 })
      .mockResolvedValueOnce({
        results: [{ id: 321, name: 'TMDB series' }],
        page: 1,
      });
    const find = vi.spyOn(CatalogTitle, 'find');
    const create = vi.spyOn(CatalogTitle, 'create');

    const failedProvider = await request('/api/v2/catalog/tv/search?q=series');
    expect(failedProvider.status).toBe(200);
    await expect(failedProvider.json()).resolves.toMatchObject({
      source: 'tmdb',
      results: [{ identity: tmdbIdentity, title: 'TMDB series' }],
    });

    const emptyProvider = await request('/api/v2/catalog/tv/search?q=series');
    expect(emptyProvider.status).toBe(200);
    await expect(emptyProvider.json()).resolves.toMatchObject({
      source: 'tmdb',
      results: [],
    });

    const unusableProvider = await request('/api/v2/catalog/tv/search?q=series');
    expect(unusableProvider.status).toBe(200);
    await expect(unusableProvider.json()).resolves.toMatchObject({
      source: 'tmdb',
      results: [{ identity: tmdbIdentity, title: 'TMDB series' }],
    });
    expect(find).not.toHaveBeenCalled();
    expect(create).not.toHaveBeenCalled();
    expect(providerMocks.tmdbGet).toHaveBeenCalledTimes(3);
  });

  it('serves V2 home and browse rails from FrameXTV, with paginated TMDB fallback', async () => {
    providerMocks.fetchFrameXtvHome.mockResolvedValue({
      hero: { id: 'fx-home', title: 'Home hero', type: 'movie' },
      rails: {
        trending_movies: {
          results: [{ id: 'fx-movie', title: 'Trending movie' }],
          total_pages: 1,
        },
        trending_tv: {
          results: [{ id: 'fx-tv', name: 'Trending series', type: 'tv' }],
        },
      },
    });
    providerMocks.tmdbGet
      .mockResolvedValueOnce({
        results: [{ id: 501, title: 'Popular movie', poster_path: '/p.jpg' }],
        total_pages: 10,
        total_results: 200,
      })
      .mockResolvedValueOnce({
        results: [{ id: 502, name: 'Popular series', media_type: 'tv' }],
      })
      .mockResolvedValueOnce({
        results: [{ id: 501, title: 'Popular movie', poster_path: '/p.jpg' }],
        total_pages: 10,
        total_results: 200,
      })
      .mockResolvedValueOnce({
        results: [{ id: 502, name: 'Popular series', media_type: 'tv' }],
      });

    const home = await request('/api/v2/catalog/home');
    expect(home.status).toBe(200);
    await expect(home.json()).resolves.toMatchObject({
      source: 'mixed',
      hero: {
        identity: createTitleIdentity('framextv', 'fx-home', 'movie'),
      },
      rails: {
        trending_movies: {
          results: [{
            identity: createTitleIdentity('framextv', 'fx-movie', 'movie'),
          }],
        },
        trending_tv: {
          results: [{
            identity: createTitleIdentity('framextv', 'fx-tv', 'tv'),
          }],
        },
        popular_movies: {
          source: 'tmdb',
          results: [{
            identity: createTitleIdentity('tmdb', 501, 'movie'),
          }],
        },
        popular_tv: {
          source: 'tmdb',
          results: [{
            identity: createTitleIdentity('tmdb', 502, 'tv'),
          }],
        },
      },
    });

    const popularMovies = await request('/api/v2/catalog/movies/popular?page=1');
    expect(popularMovies.status).toBe(200);
    await expect(popularMovies.json()).resolves.toMatchObject({
      source: 'tmdb',
      page: 1,
      results: [{
        identity: createTitleIdentity('tmdb', 501, 'movie'),
        posterPath: '/p.jpg',
      }],
    });

    const popularTv = await request('/api/v2/catalog/tv/popular?page=2');
    expect(popularTv.status).toBe(200);
    await expect(popularTv.json()).resolves.toMatchObject({
      source: 'tmdb',
      page: 2,
      results: [{
        identity: createTitleIdentity('tmdb', 502, 'tv'),
      }],
    });
    expect(providerMocks.fetchFrameXtvHome).toHaveBeenCalledTimes(2);
    expect(providerMocks.tmdbGet).toHaveBeenNthCalledWith(
      1,
      '/movie/popular',
      expect.objectContaining({ page: '1' }),
    );
    expect(providerMocks.tmdbGet).toHaveBeenNthCalledWith(
      2,
      '/tv/popular',
      expect.objectContaining({ page: '1' }),
    );
    expect(providerMocks.tmdbGet).toHaveBeenNthCalledWith(
      3,
      '/movie/popular',
      expect.objectContaining({ page: '1' }),
    );
    expect(providerMocks.tmdbGet).toHaveBeenNthCalledWith(
      4,
      '/tv/popular',
      expect.objectContaining({ page: '2' }),
    );
  });

  it('validates catalogue pagination and exposes a separate authenticated registration', async () => {
    const identity = createTitleIdentity('framextv', 'fx-register', 'movie');
    const existing = makeTitle('canonical-registered', [identity]);
    const find = vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(findQuery([]) as never)
      .mockReturnValueOnce(findQuery([existing]) as never);
    const create = vi.spyOn(CatalogTitle, 'create')
      .mockResolvedValueOnce(existing as never);

    const invalidPage = await request('/api/v2/catalog/movies/popular?page=501');
    expect(invalidPage.status).toBe(400);

    const unauthenticated = await request('/api/v2/catalog/identities', {
      method: 'POST',
      body: { identity },
    });
    expect(unauthenticated.status).toBe(401);

    const first = await request('/api/v2/catalog/identities', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: { identity },
    });
    const second = await request('/api/v2/catalog/identities', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: { identity },
    });
    expect(first.status).toBe(201);
    expect(second.status).toBe(201);
    await expect(first.json()).resolves.toMatchObject({
      canonicalTitleId: 'canonical-registered',
      identity,
    });
    expect(create).toHaveBeenCalledOnce();
    expect(find).toHaveBeenCalledTimes(2);
    expect(areProviderV2WritesEnabled('production')).toBe(false);
    expect(areProviderV2WritesEnabled('test')).toBe(true);
  });

  it('returns a conflict for a duplicate alias during explicit registration', async () => {
    const identity = createTitleIdentity('framextv', 'fx-conflict', 'movie');
    vi.spyOn(CatalogTitle, 'find').mockReturnValue(
      findQuery([
        makeTitle('canonical-a', []),
        makeTitle('canonical-b', []),
      ]) as never,
    );
    const create = vi.spyOn(CatalogTitle, 'create');

    const response = await request('/api/v2/catalog/identities', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: { identity },
    });
    expect(response.status).toBe(409);
    expect(create).not.toHaveBeenCalled();
  });

  it('ignores unverified cross-provider fields and links aliases only with explicit provenance', async () => {
    const unverifiedIdentity = createTitleIdentity(
      'framextv',
      'fx-unverified',
      'movie',
    );
    providerMocks.fetchFrameXtvSearch.mockResolvedValueOnce({
      results: [
        {
          id: 'fx-unverified',
          title: 'Same title',
          type: 'movie',
          tmdb_id: 987,
        },
      ],
    });
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(findQuery([]) as never)
      .mockReturnValueOnce(findQuery([]) as never)
      .mockReturnValueOnce(findQuery([]) as never);
    const create = vi.spyOn(CatalogTitle, 'create').mockResolvedValueOnce(
      makeTitle('canonical-verified', []) as never,
    );

    const search = await request('/api/v2/catalog/movies/search?q=same');
    expect(search.status).toBe(200);
    expect(create).not.toHaveBeenCalled();
    expect(JSON.stringify(await search.json())).not.toContain('canonical-tmdb');

    const verifiedMapping = await linkVerifiedProviderAliases(
      createTitleIdentity('framextv', 'fx-verified', 'movie'),
      createTitleIdentity('tmdb', 987, 'movie'),
      {
        verificationMethod: 'reviewed-crosswalk',
        verifiedBy: 'catalog-team',
        verifiedAt: new Date('2026-03-01T00:00:00.000Z'),
      },
    );
    expect(verifiedMapping.canonicalTitleId).toBe('canonical-verified');
    expect(create).toHaveBeenCalledWith(
      expect.objectContaining({
        aliases: [
          expect.objectContaining({
            provider: 'framextv',
            providerId: 'fx-verified',
          }),
          expect.objectContaining({
            provider: 'tmdb',
            providerId: '987',
            verifiedMapping: expect.objectContaining({
              verificationMethod: 'reviewed-crosswalk',
            }),
          }),
        ],
      }),
    );
    await expect(
      linkVerifiedProviderAliases(
        createTitleIdentity('framextv', 'fx-unverified-2', 'movie'),
        createTitleIdentity('tmdb', 987, 'movie'),
        undefined,
      ),
    ).rejects.toThrow(/provenance is required/);
  });

  it('resolves registered provider identities and rejects invalid, unknown, and ambiguous aliases', async () => {
    const identity = createTitleIdentity('tmdb', 12345, 'movie');
    const title = makeTitle('canonical-a', [identity]);
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(findQuery([title]) as never)
      .mockReturnValueOnce(findQuery([]) as never)
      .mockReturnValueOnce(
        findQuery([
          makeTitle('canonical-a', [identity]),
          makeTitle('canonical-b', [identity]),
        ]) as never,
      );

    const found = await request(
      `/api/v2/catalog/titles?identity=${identityQuery(identity)}`,
    );
    expect(found.status).toBe(200);
    await expect(found.json()).resolves.toMatchObject({
      canonicalTitleId: 'canonical-a',
      identity,
      aliases: [identity],
    });

    const invalid = await request(
      '/api/v2/catalog/titles?identity=v1%3Aother%3Amovie%3Astring%3A123',
    );
    expect(invalid.status).toBe(400);

    const unknown = await request(
      `/api/v2/catalog/titles?identity=${identityQuery(identity)}`,
    );
    expect(unknown.status).toBe(404);

    const ambiguous = await request(
      `/api/v2/catalog/titles?identity=${identityQuery(identity)}`,
    );
    expect(ambiguous.status).toBe(409);
  });

  it('uses the requested provider for details and permits fallback only for verified aliases', async () => {
    const framextvIdentity = createTitleIdentity('framextv', 'fx-123', 'movie');
    const framextvAlias = {
      ...framextvIdentity,
      verifiedMapping: {
        verificationMethod: 'reviewed-crosswalk',
        verifiedBy: 'catalog-team',
        verifiedAt: new Date('2026-03-01T00:00:00.000Z'),
      },
    };
    const tmdbAlias = createTitleIdentity('tmdb', 12345, 'movie');
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(
        findQuery([makeTitle('canonical-a', [framextvIdentity, tmdbAlias])]) as never,
      )
      .mockReturnValueOnce(
        findQuery([makeTitle('canonical-a', [framextvAlias, tmdbAlias])]) as never,
      );
    providerMocks.fetchFrameXtvDetails
      .mockResolvedValueOnce({ id: 'fx-123', title: 'FrameXTV title' })
      .mockRejectedValueOnce(new Error('upstream unavailable'))
      .mockRejectedValueOnce(new Error('upstream unavailable'));
    providerMocks.tmdbGet.mockResolvedValueOnce({ id: 12345, title: 'TMDB title' });

    const framextv = await request(
      `/api/v2/catalog/details?identity=${identityQuery(framextvIdentity)}`,
    );
    expect(framextv.status).toBe(200);
    await expect(framextv.json()).resolves.toMatchObject({
      source: 'framextv',
      details: { id: 'fx-123' },
    });
    expect(providerMocks.fetchFrameXtvDetails).toHaveBeenNthCalledWith(
      1,
      'fx-123',
      'movie',
    );

    const unmapped = await request(
      `/api/v2/catalog/details?identity=${identityQuery(framextvIdentity)}`,
    );
    expect(unmapped.status).toBe(502);
    expect(providerMocks.tmdbGet).not.toHaveBeenCalled();

    const mapped = await request(
      `/api/v2/catalog/details?identity=${identityQuery(framextvIdentity)}`,
    );
    expect(mapped.status).toBe(200);
    await expect(mapped.json()).resolves.toMatchObject({
      source: 'tmdb_verified_fallback',
      details: { id: '12345' },
    });
    expect(providerMocks.tmdbGet).toHaveBeenCalledWith(
      '/movie/12345',
      expect.objectContaining({ language: 'en-US' }),
    );
  });

  it('fetches TMDB identities directly without passing them through FrameXTV', async () => {
    const identity = createTitleIdentity('tmdb', 456, 'tv');
    const find = vi.spyOn(CatalogTitle, 'find');
    providerMocks.tmdbGet.mockResolvedValueOnce({ id: 456, name: 'A series' });

    const response = await request(
      `/api/v2/catalog/details?identity=${identityQuery(identity)}`,
    );
    expect(response.status).toBe(200);
    await expect(response.json()).resolves.toMatchObject({
      source: 'tmdb',
      details: { id: '456' },
    });
    expect(find).not.toHaveBeenCalled();
    expect(providerMocks.fetchFrameXtvDetails).not.toHaveBeenCalled();
    expect(providerMocks.tmdbGet).toHaveBeenCalledWith(
      '/tv/456',
      expect.objectContaining({ language: 'en-US' }),
    );
  });

  it('creates identity-aware reviews without changing v1 numeric review behavior', async () => {
    const identity = createTitleIdentity('framextv', 'fx-123', 'movie');
    const title = makeTitle('canonical-a', [identity]);
    vi.spyOn(CatalogTitle, 'find').mockReturnValue(findQuery([title]) as never);
    const providerReview = new ProviderReview({
      uid: 'account-a',
      canonicalTitleId: 'canonical-a',
      identity,
      verdict: 'goated_fr',
      rating: 4.5,
      body: 'Great film',
      containsSpoilers: false,
      createdAt: new Date('2026-03-01T00:00:00.000Z'),
    });
    const v2Write = vi
      .spyOn(ProviderReview, 'findOneAndUpdate')
      .mockResolvedValue(providerReview as never);
    vi.spyOn(User, 'findOne').mockReturnValue(
      userQuery({
        name: 'Public Name',
        username: 'public_name',
        avatar: '',
        email: 'private@example.test',
      }) as never,
    );

    const v2 = await request('/api/v2/reviews', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: {
        identity,
        verdict: 'goated_fr',
        rating: 4.5,
        body: 'Great film',
      },
    });
    expect(v2.status).toBe(200);
    const v2Body = await v2.json() as Record<string, unknown>;
    expect(v2Write).toHaveBeenCalledWith(
      { uid: 'account-a', canonicalTitleId: 'canonical-a' },
      expect.objectContaining({
        $setOnInsert: { identity },
        $set: expect.objectContaining({ rating: 4.5 }),
      }),
      expect.any(Object),
    );
    expect(JSON.stringify(v2Body)).not.toContain('private@example.test');
    expect(JSON.stringify(v2Body)).not.toContain('account-a');

    const invalid = await request('/api/v2/reviews', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: {
        identity: { provider: 'legacy', providerId: '123', providerIdType: 'number', mediaType: 'movie' },
        verdict: 'goated_fr',
        rating: 4.5,
      },
    });
    expect(invalid.status).toBe(400);
    expect(v2Write).toHaveBeenCalledOnce();

    const legacyReview = new Review({
      uid: 'account-a',
      titleId: 123,
      verdict: 'goated_fr',
      rating: 4.5,
      body: 'Legacy numeric review',
      containsSpoilers: false,
    });
    vi.spyOn(Review, 'find').mockReturnValue(
      sortQuery([legacyReview]) as never,
    );
    vi.spyOn(User, 'findOne').mockReturnValue(
      userQuery({
        name: 'Public Name',
        username: 'public_name',
        avatar: '',
      }) as never,
    );
    const v1 = await request('/api/v1/reviews/title/123');
    expect(v1.status).toBe(200);
    await expect(v1.json()).resolves.toMatchObject({
      reviews: [{ titleId: 123, body: 'Legacy numeric review' }],
    });

    const publicReview = new ProviderReview({
      uid: 'account-a',
      canonicalTitleId: 'canonical-a',
      identity,
      verdict: 'goated_fr',
      rating: 4.5,
      body: 'Great film',
      containsSpoilers: false,
    });
    vi.spyOn(ProviderReview, 'find').mockReturnValue(
      sortQuery([publicReview]) as never,
    );
    vi.spyOn(User, 'findOne').mockReturnValue(
      userQuery({
        name: 'Public Name',
        username: 'public_name',
        avatar: '',
      }) as never,
    );
    const publicV2Reviews = await request(
      `/api/v2/reviews/title?identity=${identityQuery(identity)}`,
    );
    expect(publicV2Reviews.status).toBe(200);
    await expect(publicV2Reviews.json()).resolves.toMatchObject({
      canonicalTitleId: 'canonical-a',
      reviews: [{ identity, author: { username: 'public_name' } }],
    });

    const removeReview = vi
      .spyOn(ProviderReview, 'findOneAndDelete')
      .mockResolvedValue(publicReview as never);
    const deleted = await request(
      `/api/v2/reviews/title?identity=${identityQuery(identity)}`,
      { method: 'DELETE', token: 'mock_token_account-a' },
    );
    expect(deleted.status).toBe(200);
    expect(removeReview).toHaveBeenCalledWith({
      uid: 'account-a',
      canonicalTitleId: 'canonical-a',
    });
  });

  it('adds provider-aware watchlist items only after identity resolution and requires auth', async () => {
    const identity = createTitleIdentity('tmdb', 789, 'tv');
    const title = makeTitle('canonical-tv', [identity]);
    vi.spyOn(CatalogTitle, 'find').mockReturnValue(findQuery([title]) as never);
    const saved = new ProviderWatchlistItem({
      uid: 'account-a',
      canonicalTitleId: 'canonical-tv',
      identity,
      addedAt: new Date('2026-03-01T00:00:00.000Z'),
    });
    const write = vi
      .spyOn(ProviderWatchlistItem, 'findOneAndUpdate')
      .mockResolvedValue(saved as never);

    const unauthorized = await request('/api/v2/watchlist', {
      method: 'POST',
      body: { identity },
    });
    expect(unauthorized.status).toBe(401);

    const added = await request('/api/v2/watchlist', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: { identity },
    });
    expect(added.status).toBe(200);
    await expect(added.json()).resolves.toMatchObject({
      item: { canonicalTitleId: 'canonical-tv', identity },
    });
    expect(write).toHaveBeenCalledWith(
      { uid: 'account-a', canonicalTitleId: 'canonical-tv' },
      expect.objectContaining({ $setOnInsert: { identity, addedAt: expect.any(Date) } }),
      expect.any(Object),
    );

    const stored = [saved];
    vi.spyOn(ProviderWatchlistItem, 'find').mockReturnValue(
      sortQuery(stored) as never,
    );
    const current = await request('/api/v2/watchlist/me', {
      token: 'mock_token_account-a',
    });
    expect(current.status).toBe(200);
    await expect(current.json()).resolves.toMatchObject({
      items: [{ canonicalTitleId: 'canonical-tv', identity }],
    });

    const remove = vi
      .spyOn(ProviderWatchlistItem, 'findOneAndDelete')
      .mockResolvedValue(saved as never);
    const deleted = await request(
      `/api/v2/watchlist/item?identity=${identityQuery(identity)}`,
      { method: 'DELETE', token: 'mock_token_account-a' },
    );
    expect(deleted.status).toBe(200);
    expect(remove).toHaveBeenCalledWith({
      uid: 'account-a',
      canonicalTitleId: 'canonical-tv',
    });
  });

  it('saves custom-list identity items in order and rejects unknown aliases before writing', async () => {
    const firstIdentity = createTitleIdentity('framextv', 'fx-a', 'movie');
    const secondIdentity = createTitleIdentity('tmdb', 22, 'tv');
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(findQuery([makeTitle('canonical-a', [firstIdentity])]) as never)
      .mockReturnValueOnce(findQuery([makeTitle('canonical-b', [secondIdentity])]) as never)
      .mockReturnValue(findQuery([]) as never);
    const saved = new ProviderList({
      uid: 'account-a',
      listId: 'favorites-v2',
      title: 'Favorites',
      description: '',
      items: [
        { canonicalTitleId: 'canonical-a', identity: firstIdentity },
        { canonicalTitleId: 'canonical-b', identity: secondIdentity },
      ],
    });
    const write = vi
      .spyOn(ProviderList, 'findOneAndUpdate')
      .mockResolvedValue(saved as never);

    const created = await request('/api/v2/lists', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: {
        id: 'favorites-v2',
        title: 'Favorites',
        items: [firstIdentity, secondIdentity],
      },
    });
    expect(created.status).toBe(200);
    await expect(created.json()).resolves.toMatchObject({
      list: {
        id: 'favorites-v2',
        items: [
          { canonicalTitleId: 'canonical-a', identity: firstIdentity },
          { canonicalTitleId: 'canonical-b', identity: secondIdentity },
        ],
      },
    });
    expect(write).toHaveBeenCalledWith(
      { uid: 'account-a', listId: 'favorites-v2' },
      expect.objectContaining({
        $set: {
          title: 'Favorites',
          description: '',
          items: [
            { canonicalTitleId: 'canonical-a', identity: firstIdentity },
            { canonicalTitleId: 'canonical-b', identity: secondIdentity },
          ],
        },
      }),
      expect.any(Object),
    );

    vi.spyOn(ProviderList, 'findOne').mockResolvedValue(saved as never);
    const fetched = await request('/api/v2/lists/favorites-v2', {
      token: 'mock_token_account-a',
    });
    expect(fetched.status).toBe(200);
    await expect(fetched.json()).resolves.toMatchObject({
      list: {
        id: 'favorites-v2',
        items: [
          { canonicalTitleId: 'canonical-a', identity: firstIdentity },
          { canonicalTitleId: 'canonical-b', identity: secondIdentity },
        ],
      },
    });

    const remove = vi
      .spyOn(ProviderList, 'findOneAndDelete')
      .mockResolvedValue(saved as never);
    const deleted = await request('/api/v2/lists/favorites-v2', {
      method: 'DELETE',
      token: 'mock_token_account-a',
    });
    expect(deleted.status).toBe(200);
    expect(remove).toHaveBeenCalledWith({
      uid: 'account-a',
      listId: 'favorites-v2',
    });

    const unknown = await request('/api/v2/lists', {
      method: 'POST',
      token: 'mock_token_account-a',
      body: {
        title: 'Invalid',
        items: [firstIdentity, secondIdentity],
      },
    });
    expect(unknown.status).toBe(404);
    expect(write).toHaveBeenCalledOnce();
  });
});
