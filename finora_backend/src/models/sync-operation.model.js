import mongoose from 'mongoose';

const syncOperationSchema = new mongoose.Schema({
  userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, immutable: true },
  operationId: { type: String, required: true, maxlength: 80 },
  result: { type: mongoose.Schema.Types.Mixed, required: true },
}, { timestamps: true, versionKey: false });

syncOperationSchema.index({ userId: 1, operationId: 1 }, { unique: true, name: 'uniq_sync_operation_per_user' });
syncOperationSchema.index({ createdAt: 1 }, { expireAfterSeconds: 7776000, name: 'ttl_sync_operation_receipts_90_days' });

export const SyncOperation = mongoose.model('SyncOperation', syncOperationSchema);
