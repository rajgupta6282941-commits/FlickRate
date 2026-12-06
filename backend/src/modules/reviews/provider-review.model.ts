import mongoose, { Document, Schema } from 'mongoose';
import {
  createTitleIdentitySchema,
} from '../catalog/catalog-title.model.js';
import type { CanonicalTitleIdentity } from '../catalog/title-identity.js';

export interface IProviderReview extends Document {
  uid: string;
  canonicalTitleId: string;
  identity: CanonicalTitleIdentity;
  verdict: string;
  rating: number;
  body: string;
  containsSpoilers: boolean;
  createdAt: Date;
}

const ProviderReviewSchema = new Schema<IProviderReview>(
  {
    uid: { type: String, required: true },
    canonicalTitleId: { type: String, required: true },
    identity: { type: createTitleIdentitySchema(), required: true },
    verdict: { type: String, required: true },
    rating: { type: Number, required: true, min: 0.5, max: 5 },
    body: { type: String, default: '' },
    containsSpoilers: { type: Boolean, default: false },
    createdAt: { type: Date, default: Date.now },
  },
  { strict: 'throw' },
);

ProviderReviewSchema.index(
  { uid: 1, canonicalTitleId: 1 },
  { unique: true, name: 'provider_review_uid_title_unique' },
);
ProviderReviewSchema.index(
  { canonicalTitleId: 1, createdAt: -1 },
  { name: 'provider_review_title_created_at' },
);

export const ProviderReview = mongoose.model<IProviderReview>(
  'ProviderReviewV2',
  ProviderReviewSchema,
  'provider_title_reviews_v2',
);
