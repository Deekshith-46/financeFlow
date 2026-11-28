import mongoose from 'mongoose';

const syncCounterSchema = new mongoose.Schema({
  userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true },
  sequence: { type: Number, required: true, default: 0 },
}, { versionKey: false });

export const SyncCounter = mongoose.model('SyncCounter', syncCounterSchema);
