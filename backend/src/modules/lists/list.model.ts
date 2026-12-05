import mongoose, { Schema, Document } from 'mongoose';

export interface IList extends Document {
  uid: string;
  listId: string;
  title: string;
  description: string;
  movieIds: number[];
  createdAt: Date;
}

const ListSchema = new Schema<IList>({
  uid: { type: String, required: true, index: true },
  listId: { type: String, required: true, index: true },
  title: { type: String, required: true },
  description: { type: String, default: '' },
  movieIds: { type: [Number], default: [] },
  createdAt: { type: Date, default: Date.now },
});

ListSchema.index({ uid: 1, listId: 1 }, { unique: true });

export const CustomListModel = mongoose.model<IList>('CustomList', ListSchema);
