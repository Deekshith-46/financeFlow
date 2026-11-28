import mongoose from 'mongoose';

const syncChangeSchema = new mongoose.Schema({
  userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, immutable: true },
  sequence: { type: Number, required: true },
  entityType: { type: String, enum: ['incomeCategory', 'expenseCategory', 'incomeTransaction', 'expenseTransaction', 'account'], required: true },
  clientId: { type: String, required: true },
  serverId: { type: String, required: true },
  operation: { type: String, enum: ['UPSERT', 'DELETE'], required: true },
  version: { type: Number, required: true },
  serverUpdatedAt: { type: Date, required: true },
  deletedAt: { type: Date, default: null },
  data: { type: mongoose.Schema.Types.Mixed, default: null },
}, { timestamps: true, versionKey: false });

syncChangeSchema.index({ userId: 1, sequence: 1 }, { unique: true, name: 'uniq_user_change_sequence' });
syncChangeSchema.index({ userId: 1, entityType: 1, clientId: 1, version: 1 });

export const SyncChange = mongoose.model('SyncChange', syncChangeSchema);
