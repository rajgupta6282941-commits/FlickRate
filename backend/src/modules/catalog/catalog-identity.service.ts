import { CatalogTitle, titleAliasFilter, toCatalogTitleAlias } from './catalog-title.model.js';
import {
  parseTitleIdentity,
  validateTitleIdentity,
  type CanonicalTitleIdentity,
} from './title-identity.js';
import type { ITitleMappingProvenance } from './catalog-title.model.js';

export class CatalogTitleIdentityConflictError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'CatalogTitleIdentityConflictError';
  }
}

export class CatalogTitleNotFoundError extends Error {
  constructor() {
    super('The provider identity is not registered.');
    this.name = 'CatalogTitleNotFoundError';
  }
}

export async function resolveCatalogTitleIdentity(value: unknown): Promise<{
  identity: CanonicalTitleIdentity;
  catalogTitle: InstanceType<typeof CatalogTitle>;
}> {
  const identity = parseTitleIdentity(value);
  const catalogTitle = await findCatalogTitleByAlias(identity);
  if (!catalogTitle) throw new CatalogTitleNotFoundError();
  return { identity, catalogTitle };
}

export async function registerCatalogTitleIdentity(
  value: unknown,
): Promise<{
  identity: CanonicalTitleIdentity;
  catalogTitle: InstanceType<typeof CatalogTitle>;
}> {
  const identity = validateTitleIdentity(value);
  const existing = await findCatalogTitleByAlias(identity);
  if (existing) return { identity, catalogTitle: existing };

  try {
    const catalogTitle = await CatalogTitle.create({
      aliases: [toCatalogTitleAlias(identity)],
    });
    return { identity, catalogTitle };
  } catch (error) {
    if (!isDuplicateKeyError(error)) throw error;

    const concurrentlyRegistered = await findCatalogTitleByAlias(identity);
    if (concurrentlyRegistered) {
      return { identity, catalogTitle: concurrentlyRegistered };
    }

    throw new CatalogTitleIdentityConflictError(
      'The provider identity could not be registered without a conflict.',
    );
  }
}

export async function findCatalogTitleByAlias(
  value: unknown,
): Promise<InstanceType<typeof CatalogTitle> | null> {
  const identity = validateTitleIdentity(value);
  const matches = await CatalogTitle.find(titleAliasFilter(identity))
    .limit(2)
    .exec();
  if (matches.length > 1) {
    throw new CatalogTitleIdentityConflictError(
      'The provider identity is assigned to multiple catalog titles.',
    );
  }
  return matches[0] ?? null;
}

export async function resolveCanonicalTitleId(
  value: unknown,
): Promise<string | null> {
  const catalogTitle = await findCatalogTitleByAlias(value);
  return catalogTitle?.canonicalTitleId ?? null;
}

export async function linkVerifiedProviderAliases(
  firstValue: unknown,
  secondValue: unknown,
  provenanceValue: unknown,
): Promise<InstanceType<typeof CatalogTitle>> {
  const first = validateTitleIdentity(firstValue);
  const second = validateTitleIdentity(secondValue);
  const provenance = validateMappingProvenance(provenanceValue);

  if (first.provider === second.provider) {
    throw new CatalogTitleIdentityConflictError(
      'Verified cross-provider mappings require different providers.',
    );
  }
  if (first.mediaType !== second.mediaType) {
    throw new CatalogTitleIdentityConflictError(
      'Verified aliases must refer to the same media type.',
    );
  }

  const [firstTitle, secondTitle] = await Promise.all([
    findCatalogTitleByAlias(first),
    findCatalogTitleByAlias(second),
  ]);

  if (firstTitle && secondTitle) {
    if (!sameDocument(firstTitle, secondTitle)) {
      throw new CatalogTitleIdentityConflictError(
        'The provider aliases are already assigned to different catalog titles.',
      );
    }
    return ensureMappingProvenance(
      firstTitle,
      second,
      provenance,
    );
  }

  const existingTitle = firstTitle ?? secondTitle;
  const aliasToAdd = toCatalogTitleAlias(
    firstTitle ? second : first,
    provenance,
  );

  if (existingTitle) {
    try {
      const updated = await CatalogTitle.findOneAndUpdate(
        {
          canonicalTitleId: existingTitle.canonicalTitleId,
          aliases: {
            $not: {
              $elemMatch: titleAliasFilter(
                firstTitle ? second : first,
              ).aliases.$elemMatch,
            },
          },
        },
        { $push: { aliases: aliasToAdd } },
        { new: true, runValidators: true },
      ).exec();
      if (updated) return updated;
    } catch (error) {
      if (!isDuplicateKeyError(error)) throw error;
    }

    return resolveConcurrentAliasLink(first, second, provenance);
  }

  try {
    return await CatalogTitle.create({
      aliases: [
        toCatalogTitleAlias(first),
        toCatalogTitleAlias(second, provenance),
      ],
    });
  } catch (error) {
    if (!isDuplicateKeyError(error)) throw error;
  }

  return resolveConcurrentAliasLink(first, second, provenance);
}

function validateMappingProvenance(value: unknown): ITitleMappingProvenance {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new CatalogTitleIdentityConflictError(
      'Verified mapping provenance is required.',
    );
  }

  const provenance = value as Record<string, unknown>;
  if (
    typeof provenance.verificationMethod !== 'string' ||
    provenance.verificationMethod.trim().length === 0 ||
    typeof provenance.verifiedBy !== 'string' ||
    provenance.verifiedBy.trim().length === 0
  ) {
    throw new CatalogTitleIdentityConflictError(
      'Mapping verification method and verifier are required.',
    );
  }

  const verifiedAt =
    provenance.verifiedAt instanceof Date
      ? new Date(provenance.verifiedAt)
      : new Date(String(provenance.verifiedAt));
  if (Number.isNaN(verifiedAt.getTime())) {
    throw new CatalogTitleIdentityConflictError(
      'Mapping verification time must be a valid date.',
    );
  }

  if (
    provenance.evidenceReference !== undefined &&
    (typeof provenance.evidenceReference !== 'string' ||
      provenance.evidenceReference.trim().length === 0)
  ) {
    throw new CatalogTitleIdentityConflictError(
      'Mapping evidence reference must be a non-empty string when supplied.',
    );
  }

  return {
    verificationMethod: provenance.verificationMethod.trim(),
    verifiedBy: provenance.verifiedBy.trim(),
    verifiedAt,
    ...(typeof provenance.evidenceReference === 'string'
      ? { evidenceReference: provenance.evidenceReference.trim() }
      : {}),
  };
}

async function ensureMappingProvenance(
  catalogTitle: InstanceType<typeof CatalogTitle>,
  identity: CanonicalTitleIdentity,
  provenance: ITitleMappingProvenance,
): Promise<InstanceType<typeof CatalogTitle>> {
  const alias = catalogTitle.aliases.find(
    (candidate) =>
      candidate.provider === identity.provider &&
      candidate.mediaType === identity.mediaType &&
      candidate.providerIdType === identity.providerIdType &&
      candidate.providerId === identity.providerId,
  );
  if (!alias) {
    throw new CatalogTitleIdentityConflictError(
      'The catalog title no longer contains the requested provider alias.',
    );
  }
  if (alias.verifiedMapping) return catalogTitle;

  const updated = await CatalogTitle.findOneAndUpdate(
    {
      canonicalTitleId: catalogTitle.canonicalTitleId,
      ...titleAliasFilter(identity),
    },
    { $set: { 'aliases.$[alias].verifiedMapping': provenance } },
    {
      new: true,
      runValidators: true,
      arrayFilters: [
        {
          'alias.provider': identity.provider,
          'alias.mediaType': identity.mediaType,
          'alias.providerIdType': identity.providerIdType,
          'alias.providerId': identity.providerId,
          'alias.verifiedMapping': { $exists: false },
        },
      ],
    },
  ).exec();
  if (updated) return updated;

  const current = await findCatalogTitleByAlias(identity);
  const currentAlias = current?.aliases.find(
    (candidate) =>
      candidate.provider === identity.provider &&
      candidate.mediaType === identity.mediaType &&
      candidate.providerIdType === identity.providerIdType &&
      candidate.providerId === identity.providerId,
  );
  if (current && sameDocument(current, catalogTitle) && currentAlias?.verifiedMapping) {
    return current;
  }
  throw new CatalogTitleIdentityConflictError(
    'The provider alias changed while mapping provenance was being recorded.',
  );
}

async function resolveConcurrentAliasLink(
  first: CanonicalTitleIdentity,
  second: CanonicalTitleIdentity,
  provenance: ITitleMappingProvenance,
): Promise<InstanceType<typeof CatalogTitle>> {
  const [firstTitle, secondTitle] = await Promise.all([
    findCatalogTitleByAlias(first),
    findCatalogTitleByAlias(second),
  ]);

  if (
    firstTitle &&
    secondTitle &&
    sameDocument(firstTitle, secondTitle)
  ) {
    return ensureMappingProvenance(firstTitle, second, provenance);
  }

  throw new CatalogTitleIdentityConflictError(
    'A provider alias was concurrently assigned to a different catalog title.',
  );
}

function sameDocument(
  first: InstanceType<typeof CatalogTitle>,
  second: InstanceType<typeof CatalogTitle>,
): boolean {
  return first.canonicalTitleId === second.canonicalTitleId;
}

function isDuplicateKeyError(error: unknown): boolean {
  return (
    typeof error === 'object' &&
    error !== null &&
    'code' in error &&
    error.code === 11000
  );
}
