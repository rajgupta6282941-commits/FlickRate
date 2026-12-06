export const TITLE_PROVIDERS = ['framextv', 'tmdb'] as const;
export const TITLE_MEDIA_TYPES = ['movie', 'tv'] as const;

export type TitleProvider = (typeof TITLE_PROVIDERS)[number];
export type TitleMediaType = (typeof TITLE_MEDIA_TYPES)[number];
export type ProviderIdType = 'string' | 'number';

export interface CanonicalTitleIdentity {
  provider: TitleProvider;
  providerId: string;
  providerIdType: ProviderIdType;
  mediaType: TitleMediaType;
}

export class TitleIdentityValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'TitleIdentityValidationError';
  }
}

export function createTitleIdentity(
  provider: unknown,
  providerId: unknown,
  mediaType: unknown,
): CanonicalTitleIdentity {
  if (typeof providerId === 'number') {
    if (!Number.isSafeInteger(providerId) || providerId < 0) {
      throw new TitleIdentityValidationError(
        'Numeric provider IDs must be non-negative safe integers.',
      );
    }

    return validateTitleIdentity({
      provider,
      providerId: String(providerId),
      providerIdType: 'number',
      mediaType,
    });
  }

  if (typeof providerId !== 'string') {
    throw new TitleIdentityValidationError(
      'Provider IDs must be strings or safe integers.',
    );
  }

  return validateTitleIdentity({
    provider,
    providerId,
    providerIdType: 'string',
    mediaType,
  });
}

export function validateTitleIdentity(
  value: unknown,
): CanonicalTitleIdentity {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new TitleIdentityValidationError('A title identity object is required.');
  }

  const identity = value as Record<string, unknown>;
  if (!isTitleProvider(identity.provider)) {
    throw new TitleIdentityValidationError('Unsupported title provider.');
  }
  if (!isTitleMediaType(identity.mediaType)) {
    throw new TitleIdentityValidationError('Unsupported title media type.');
  }
  if (identity.providerIdType !== 'string' && identity.providerIdType !== 'number') {
    throw new TitleIdentityValidationError('Unsupported provider ID data type.');
  }
  if (
    typeof identity.providerId !== 'string' ||
    identity.providerId.length === 0 ||
    identity.providerId.trim().length === 0
  ) {
    throw new TitleIdentityValidationError('A non-empty provider ID is required.');
  }

  if (identity.providerIdType === 'number') {
    const numericId = Number(identity.providerId);
    if (
      !Number.isSafeInteger(numericId) ||
      numericId < 0 ||
      String(numericId) !== identity.providerId
    ) {
      throw new TitleIdentityValidationError(
        'Numeric provider IDs must be canonical non-negative safe integers.',
      );
    }
  }

  try {
    encodeURIComponent(identity.providerId);
  } catch {
    throw new TitleIdentityValidationError(
      'Provider IDs must contain valid Unicode text.',
    );
  }

  return {
    provider: identity.provider,
    providerId: identity.providerId,
    providerIdType: identity.providerIdType,
    mediaType: identity.mediaType,
  };
}

export function serializeTitleIdentity(value: unknown): string {
  const identity = validateTitleIdentity(value);
  return [
    'v1',
    identity.provider,
    identity.mediaType,
    identity.providerIdType,
    encodeURIComponent(identity.providerId),
  ].join(':');
}

export function deserializeTitleIdentity(serialized: string): CanonicalTitleIdentity {
  if (typeof serialized !== 'string') {
    throw new TitleIdentityValidationError('A serialized title identity is required.');
  }

  const [version, provider, mediaType, providerIdType, encodedId, ...extra] =
    serialized.split(':');
  if (
    version !== 'v1' ||
    !encodedId ||
    extra.length > 0 ||
    encodedId.length === 0
  ) {
    throw new TitleIdentityValidationError('Malformed serialized title identity.');
  }

  let providerId: string;
  try {
    providerId = decodeURIComponent(encodedId);
  } catch {
    throw new TitleIdentityValidationError('Malformed encoded provider ID.');
  }

  const identity = validateTitleIdentity({
    provider,
    mediaType,
    providerIdType,
    providerId,
  });
  if (serializeTitleIdentity(identity) !== serialized) {
    throw new TitleIdentityValidationError(
      'Serialized title identity is not in canonical form.',
    );
  }

  return identity;
}

export function parseTitleIdentity(value: unknown): CanonicalTitleIdentity {
  return typeof value === 'string'
    ? deserializeTitleIdentity(value)
    : validateTitleIdentity(value);
}

function isTitleProvider(value: unknown): value is TitleProvider {
  return (
    typeof value === 'string' &&
    (TITLE_PROVIDERS as readonly string[]).includes(value)
  );
}

function isTitleMediaType(value: unknown): value is TitleMediaType {
  return (
    typeof value === 'string' &&
    (TITLE_MEDIA_TYPES as readonly string[]).includes(value)
  );
}
