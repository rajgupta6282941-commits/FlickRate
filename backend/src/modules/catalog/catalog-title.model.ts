import mongoose, { Document, Schema } from 'mongoose';
import {
  TITLE_MEDIA_TYPES,
  TITLE_PROVIDERS,
  type CanonicalTitleIdentity,
  type ProviderIdType,
  serializeTitleIdentity,
} from './title-identity.js';

export interface ITitleMappingProvenance {
  verificationMethod: string;
  verifiedBy: string;
  verifiedAt: Date;
  evidenceReference?: string;
}

export interface ICatalogTitleAlias extends CanonicalTitleIdentity {
  verifiedMapping?: ITitleMappingProvenance;
}

export interface ICatalogTitle extends Document {
  canonicalTitleId: string;
  aliases: ICatalogTitleAlias[];
  createdAt: Date;
  updatedAt: Date;
}

export const TITLE_IDENTITY_SCHEMA_FIELDS = {
  provider: {
    type: String,
    enum: TITLE_PROVIDERS,
    required: true,
  },
  providerId: { type: String, required: true },
  providerIdType: {
    type: String,
    enum: ['string', 'number'] satisfies ProviderIdType[],
    required: true,
  },
  mediaType: {
    type: String,
    enum: TITLE_MEDIA_TYPES,
    required: true,
  },
};

export function createTitleIdentitySchema() {
  return new Schema<CanonicalTitleIdentity>(TITLE_IDENTITY_SCHEMA_FIELDS, {
    _id: false,
    strict: 'throw',
  });
}

const MappingProvenanceSchema = new Schema<ITitleMappingProvenance>(
  {
    verificationMethod: { type: String, required: true, trim: true },
    verifiedBy: { type: String, required: true, trim: true },
    verifiedAt: { type: Date, required: true },
    evidenceReference: { type: String, trim: true },
  },
  { _id: false, strict: 'throw' },
);

const CatalogTitleAliasSchema = new Schema<ICatalogTitleAlias>(
  {
    ...TITLE_IDENTITY_SCHEMA_FIELDS,
    verifiedMapping: { type: MappingProvenanceSchema, default: undefined },
  },
  { _id: false, strict: 'throw' },
);

const CatalogTitleSchema = new Schema<ICatalogTitle>(
  {
    canonicalTitleId: {
      type: String,
      required: true,
      immutable: true,
      default: () => new mongoose.Types.ObjectId().toHexString(),
    },
    aliases: {
      type: [CatalogTitleAliasSchema],
      required: true,
      validate: {
        validator(aliases: ICatalogTitleAlias[]) {
          if (!Array.isArray(aliases) || aliases.length === 0) return false;
          const serialized = aliases.map((alias) =>
            serializeTitleIdentity(alias),
          );
          return new Set(serialized).size === serialized.length;
        },
        message: 'A catalog title must have unique provider aliases.',
      },
    },
  },
  { timestamps: true, strict: 'throw' },
);

CatalogTitleSchema.index(
  { canonicalTitleId: 1 },
  { unique: true, name: 'catalog_title_canonical_id_unique' },
);
CatalogTitleSchema.index(
  {
    'aliases.provider': 1,
    'aliases.mediaType': 1,
    'aliases.providerIdType': 1,
    'aliases.providerId': 1,
  },
  { unique: true, name: 'catalog_title_provider_alias_unique' },
);

export function toCatalogTitleAlias(
  identity: CanonicalTitleIdentity,
  verifiedMapping?: ITitleMappingProvenance,
): ICatalogTitleAlias {
  return {
    ...identity,
    ...(verifiedMapping ? { verifiedMapping } : {}),
  };
}

export function titleAliasFilter(identity: CanonicalTitleIdentity) {
  return {
    aliases: {
      $elemMatch: {
        provider: identity.provider,
        mediaType: identity.mediaType,
        providerIdType: identity.providerIdType,
        providerId: identity.providerId,
      },
    },
  };
}

export const CatalogTitle = mongoose.model<ICatalogTitle>(
  'CatalogTitle',
  CatalogTitleSchema,
);
