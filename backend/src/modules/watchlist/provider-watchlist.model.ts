import mongoose, { Document, Schema } from 'mongoose';
import {
  createTitleIdentitySchema,
} from '../catalog/catalog-title.model.js';
import type { CanonicalTitleIdentity } from '../catalog/title-identity.js';

export interface IProviderWatchlistItem extends Document {
  uid: string;
  canonicalTitleId: string;
  identity: CanonicalTitleIdentity;
  addedAt: Date;
}

const ProviderWatchlistItemSchema = new Schema<IProviderWatchlistItem>(
  {
    uid: { type: String, required: true },
    canonicalTitleId: { type: String, required: true },
    identity: { type: createTitleIdentitySchema(), required: true },
    addedAt: { type: Date, default: Date.now },
  },
  { strict: 'throw' },
);

ProviderWatchlistItemSchema.index(
  { uid: 1, canonicalTitleId: 1 },
  { unique: true, name: 'provider_watchlist_uid_title_unique' },
);
ProviderWatchlistItemSchema.index(
  { uid: 1, addedAt: -1 },
  { name: 'provider_watchlist_uid_added_at' },
);

export const ProviderWatchlistItem = mongoose.model<IProviderWatchlistItem>(
  'ProviderWatchlistItemV2',
  ProviderWatchlistItemSchema,
  'provider_watchlist_items_v2',
);
