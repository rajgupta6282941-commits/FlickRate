import mongoose, { Schema, Document } from 'mongoose';

export interface IWatchlistItem extends Document {
  uid: string;
  titleId: number;
  addedAt: Date;
}

const WatchlistItemSchema = new Schema<IWatchlistItem>({
  uid: { type: String, required: true, index: true },
  titleId: { type: Number, required: true, index: true },
  addedAt: { type: Date, default: Date.now },
});

WatchlistItemSchema.index({ uid: 1, titleId: 1 }, { unique: true });
WatchlistItemSchema.index({ uid: 1, addedAt: -1 });

export const WatchlistItem = mongoose.model<IWatchlistItem>(
  'WatchlistItem',
  WatchlistItemSchema,
);
