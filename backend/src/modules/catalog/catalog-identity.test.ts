import { afterEach, describe, expect, it, vi } from 'vitest';
import { CatalogTitle } from './catalog-title.model.js';
import type { ICatalogTitleAlias } from './catalog-title.model.js';
import {
  CatalogTitleIdentityConflictError,
  findCatalogTitleByAlias,
  linkVerifiedProviderAliases,
} from './catalog-identity.service.js';
import {
  createTitleIdentity,
  deserializeTitleIdentity,
  serializeTitleIdentity,
  validateTitleIdentity,
} from './title-identity.js';

const provenance = {
  verificationMethod: 'reviewed-provider-crosswalk',
  verifiedBy: 'catalog-team',
  verifiedAt: new Date('2026-03-01T00:00:00.000Z'),
  evidenceReference: 'crosswalk-record-42',
};

function queryResult<T>(value: T) {
  const query = { exec: vi.fn().mockResolvedValue(value) };
  return {
    ...query,
    limit: vi.fn().mockReturnValue(query),
  };
}

function makeCatalogTitle(
  canonicalTitleId: string,
  aliases: ICatalogTitleAlias[],
) {
  return new CatalogTitle({ canonicalTitleId, aliases });
}

afterEach(() => {
  vi.restoreAllMocks();
});

describe('canonical title identity', () => {
  it('distinguishes providers, media types, and original provider ID data types', () => {
    const framextv = createTitleIdentity('framextv', 12345, 'movie');
    const tmdb = createTitleIdentity('tmdb', 12345, 'movie');
    const tv = createTitleIdentity('tmdb', 12345, 'tv');
    const stringId = createTitleIdentity('tmdb', '12345', 'movie');

    expect(new Set([
      serializeTitleIdentity(framextv),
      serializeTitleIdentity(tmdb),
      serializeTitleIdentity(tv),
      serializeTitleIdentity(stringId),
    ]).size).toBe(4);
    expect(framextv).toMatchObject({
      providerId: '12345',
      providerIdType: 'number',
    });
    expect(stringId.providerIdType).toBe('string');
  });

  it('round-trips string IDs without losing their exact value or type', () => {
    const identity = createTitleIdentity(
      'framextv',
      'catalog:007/season 1',
      'tv',
    );

    expect(
      deserializeTitleIdentity(serializeTitleIdentity(identity)),
    ).toEqual(identity);
  });

  it('rejects missing IDs, unsafe numbers, unsupported providers, and media types', () => {
    expect(() => createTitleIdentity('tmdb', undefined, 'movie')).toThrow();
    expect(() => createTitleIdentity('tmdb', Number.MAX_SAFE_INTEGER + 1, 'movie'))
      .toThrow(/safe integers/);
    expect(() => createTitleIdentity('unknown', '123', 'movie')).toThrow(
      /Unsupported title provider/,
    );
    expect(() => createTitleIdentity('tmdb', '123', 'person')).toThrow(
      /Unsupported title media type/,
    );
    expect(() =>
      validateTitleIdentity({
        provider: 'tmdb',
        providerId: '9007199254740992',
        providerIdType: 'number',
        mediaType: 'movie',
      }),
    ).toThrow(/canonical non-negative safe integers/);
  });

  it('rejects malformed or non-canonical serialized identities', () => {
    expect(() => deserializeTitleIdentity('v1:tmdb:movie:number:01')).toThrow(
      /canonical non-negative safe integers/,
    );
    expect(() =>
      deserializeTitleIdentity('v1:tmdb:movie:string:%E0%A4%A'),
    ).toThrow(/Malformed encoded provider ID/);
  });
});

describe('catalog title aliases', () => {
  it('defines unique canonical title and provider alias indexes', () => {
    const indexes = CatalogTitle.schema.indexes();

    expect(indexes).toContainEqual([
      { canonicalTitleId: 1 },
      expect.objectContaining({
        unique: true,
        name: 'catalog_title_canonical_id_unique',
      }),
    ]);
    expect(indexes).toContainEqual([
      {
        'aliases.provider': 1,
        'aliases.mediaType': 1,
        'aliases.providerIdType': 1,
        'aliases.providerId': 1,
      },
      expect.objectContaining({
        unique: true,
        name: 'catalog_title_provider_alias_unique',
      }),
    ]);
  });

  it('looks up aliases using all provider-qualified identity dimensions', async () => {
    const identity = createTitleIdentity('tmdb', 12345, 'movie');
    const title = makeCatalogTitle('canonical-a', []);
    const find = vi
      .spyOn(CatalogTitle, 'find')
      .mockReturnValue(queryResult([title]) as never);

    await expect(findCatalogTitleByAlias(identity)).resolves.toBe(title);
    expect(find).toHaveBeenCalledWith({
      aliases: {
        $elemMatch: {
          provider: 'tmdb',
          mediaType: 'movie',
          providerIdType: 'number',
          providerId: '12345',
        },
      },
    });
  });

  it('rejects ambiguous provider aliases instead of choosing one match', async () => {
    const identity = createTitleIdentity('tmdb', 12345, 'movie');
    vi.spyOn(CatalogTitle, 'find').mockReturnValue(
      queryResult([
        makeCatalogTitle('canonical-a', []),
        makeCatalogTitle('canonical-b', []),
      ]) as never,
    );

    await expect(findCatalogTitleByAlias(identity)).rejects.toBeInstanceOf(
      CatalogTitleIdentityConflictError,
    );
  });

  it('creates a verified cross-provider mapping with its provenance', async () => {
    const first = createTitleIdentity('tmdb', 12345, 'movie');
    const second = createTitleIdentity('framextv', 'fx-abc', 'movie');
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(queryResult([]) as never)
      .mockReturnValueOnce(queryResult([]) as never);
    const created = makeCatalogTitle('canonical-a', []);
    const create = vi
      .spyOn(CatalogTitle, 'create')
      .mockResolvedValue(created as never);

    await expect(
      linkVerifiedProviderAliases(first, second, provenance),
    ).resolves.toBe(created);
    expect(create).toHaveBeenCalledWith({
      aliases: [
        expect.objectContaining({
          provider: 'tmdb',
          providerId: '12345',
          providerIdType: 'number',
        }),
        expect.objectContaining({
          provider: 'framextv',
          providerId: 'fx-abc',
          providerIdType: 'string',
          verifiedMapping: provenance,
        }),
      ],
    });
  });

  it('adds a verified alias to an existing canonical title', async () => {
    const first = createTitleIdentity('tmdb', 12345, 'movie');
    const second = createTitleIdentity('framextv', 'fx-abc', 'movie');
    const existing = makeCatalogTitle('canonical-a', [first]);
    const updated = makeCatalogTitle('canonical-a', [
      first,
      { ...second, verifiedMapping: provenance },
    ]);
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(queryResult([existing]) as never)
      .mockReturnValueOnce(queryResult([]) as never);
    const findOneAndUpdate = vi
      .spyOn(CatalogTitle, 'findOneAndUpdate')
      .mockReturnValue(queryResult(updated) as never);

    await expect(
      linkVerifiedProviderAliases(first, second, provenance),
    ).resolves.toBe(updated);
    expect(findOneAndUpdate).toHaveBeenCalledWith(
      expect.objectContaining({ canonicalTitleId: 'canonical-a' }),
      {
        $push: {
          aliases: expect.objectContaining({
            provider: 'framextv',
            providerId: 'fx-abc',
            verifiedMapping: provenance,
          }),
        },
      },
      { new: true, runValidators: true },
    );
  });

  it('records verification provenance for an already-linked alias pair', async () => {
    const first = createTitleIdentity('tmdb', 12345, 'movie');
    const second = createTitleIdentity('framextv', 'fx-abc', 'movie');
    const existing = makeCatalogTitle('canonical-a', [first, second]);
    const updated = makeCatalogTitle('canonical-a', [
      first,
      { ...second, verifiedMapping: provenance },
    ]);
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(queryResult([existing]) as never)
      .mockReturnValueOnce(queryResult([existing]) as never);
    const findOneAndUpdate = vi
      .spyOn(CatalogTitle, 'findOneAndUpdate')
      .mockReturnValue(queryResult(updated) as never);

    await expect(
      linkVerifiedProviderAliases(first, second, provenance),
    ).resolves.toBe(updated);
    expect(findOneAndUpdate).toHaveBeenCalledWith(
      expect.objectContaining({ canonicalTitleId: 'canonical-a' }),
      { $set: { 'aliases.$[alias].verifiedMapping': provenance } },
      expect.objectContaining({
        arrayFilters: [
          expect.objectContaining({
            'alias.provider': 'framextv',
            'alias.mediaType': 'movie',
            'alias.providerIdType': 'string',
            'alias.providerId': 'fx-abc',
            'alias.verifiedMapping': { $exists: false },
          }),
        ],
      }),
    );
  });

  it('rejects aliases already assigned to different catalog titles', async () => {
    const first = createTitleIdentity('tmdb', 12345, 'movie');
    const second = createTitleIdentity('framextv', 'fx-abc', 'movie');
    vi.spyOn(CatalogTitle, 'find')
      .mockReturnValueOnce(
        queryResult([makeCatalogTitle('canonical-a', [])]) as never,
      )
      .mockReturnValueOnce(
        queryResult([makeCatalogTitle('canonical-b', [])]) as never,
      );
    const create = vi.spyOn(CatalogTitle, 'create');

    await expect(
      linkVerifiedProviderAliases(first, second, provenance),
    ).rejects.toBeInstanceOf(CatalogTitleIdentityConflictError);
    expect(create).not.toHaveBeenCalled();
  });

  it('requires explicit cross-provider proof and matching media types', async () => {
    const movie = createTitleIdentity('tmdb', 12345, 'movie');
    const tv = createTitleIdentity('framextv', 'fx-abc', 'tv');

    await expect(
      linkVerifiedProviderAliases(movie, movie, provenance),
    ).rejects.toThrow(/different providers/);
    await expect(
      linkVerifiedProviderAliases(movie, tv, provenance),
    ).rejects.toThrow(/same media type/);
    await expect(
      linkVerifiedProviderAliases(movie, tv, undefined),
    ).rejects.toThrow(/provenance is required/);
  });
});
