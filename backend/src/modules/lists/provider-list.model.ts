import mongoose, { Document, Schema } from 'mongoose';
import {
  createTitleIdentitySchema,
} from '../catalog/catalog-title.model.js';
import type { CanonicalTitleIdentity } from '../catalog/title-identity.js';

export interface IProviderListItem {
  canonicalTitleId: string;
  identity: CanonicalTitleIdentity;
}

export interface IProviderList extends Document {
  uid: string;
  listId: string;
  title: string;
  description: string;
  items: IProviderListItem[];
  createdAt: Date;
  updatedAt: Date;
}

const ProviderListItemSchema = new Schema<IProviderListItem>(
  {
    canonicalTitleId: { type: String, required: true },
    identity: { type: createTitleIdentitySchema(), required: true },
  },
  { _id: false, strict: 'throw' },
);

const ProviderListSchema = new Schema<IProviderList>(
  {
    uid: { type: String, required: true },
    listId: { type: String, required: true },
    title: { type: String, required: true },
    description: { type: String, default: '' },
    items: { type: [ProviderListItemSchema], default: [] },
  },
  { timestamps: true, strict: 'throw' },
);

ProviderListSchema.index(
  { uid: 1, listId: 1 },
  { unique: true, name: 'provider_list_uid_list_unique' },
);
ProviderListSchema.index(
  { uid: 1, createdAt: -1 },
  { name: 'provider_list_uid_created_at' },
);

export const ProviderList = mongoose.model<IProviderList>(
  'ProviderListV2',
  ProviderListSchema,
  'provider_lists_v2',
);
