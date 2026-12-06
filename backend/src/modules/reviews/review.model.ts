import mongoose, { Schema, Document } from 'mongoose';

export interface IReview extends Document {
  uid: string;
  titleId: number;
  verdict: string;
  rating: number;
  body: string;
  containsSpoilers: boolean;
  name?: string;
  username?: string;
  createdAt: Date;
}

const ReviewSchema = new Schema<IReview>({
  uid: { type: String, required: true, index: true },
  titleId: { type: Number, required: true, index: true },
  verdict: { type: String, required: true },
  rating: { type: Number, required: true, min: 0.5, max: 5 },
  body: { type: String, default: '' },
  containsSpoilers: { type: Boolean, default: false },
  name: { type: String, default: '' },
  username: { type: String, default: '' },
  createdAt: { type: Date, default: Date.now },
});

ReviewSchema.index({ uid: 1, titleId: 1 }, { unique: true });
ReviewSchema.index({ titleId: 1, createdAt: -1 });

export const Review = mongoose.model<IReview>('Review', ReviewSchema);
