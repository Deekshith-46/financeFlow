import mongoose from 'mongoose';

const transactionSchema = new mongoose.Schema({
  userId: {
    type    : mongoose.Schema.Types.ObjectId,
    ref     : 'User',
    required: true,
    immutable: true,
  },
  type: { type: String, enum: ['INCOME', 'EXPENSE'], required: true },
  categoryId: { type: mongoose.Schema.Types.ObjectId, required: true },

  // ── Phase 12 ───────────────────────────────────────────────────────────────
  // Optional — null for legacy transactions created before Phase 12.
  // When present, must reference an Account that belongs to the same userId.
  // Validation of ownership happens in the controller and sync service,
  // not in the schema, so that sync operations can carry the serverId directly.
  accountId: {
    type   : mongoose.Schema.Types.ObjectId,
    ref    : 'Account',
    default: null,
  },
  // Snapshot of the account name at recording time — survives renames.
  accountSnapshotName: { type: String, default: null, maxlength: 60 },
  // ──────────────────────────────────────────────────────────────────────────

  name            : { type: String, required: true, trim: true, minlength: 1, maxlength: 100 },
  amountMinorUnits: {
    type    : Number,
    required: true,
    min     : 1,
    validate: { validator: Number.isSafeInteger, message: 'amountMinorUnits must be a safe integer.' },
  },
  currency       : { type: String, required: true, uppercase: true, minlength: 3, maxlength: 3 },
  date           : { type: Date, required: true, index: true },
  description    : { type: String, default: '', maxlength: 500 },
  notes          : { type: String, default: '', maxlength: 2000 },
  clientId       : { type: String, default: null },
  version        : { type: Number, default: 1, min: 1 },
  deletedAt      : { type: Date, default: null },
  lastOperationId: { type: String, default: null },
}, { timestamps: true, versionKey: false });

// ── Indexes ───────────────────────────────────────────────────────────────────

transactionSchema.index({ userId: 1, type: 1, date: -1 },
  { name: 'user_type_date' });

transactionSchema.index({ userId: 1, categoryId: 1, date: -1 },
  { name: 'user_category_date' });

// Phase 12: account-scoped transaction queries.
transactionSchema.index({ userId: 1, accountId: 1, date: -1 },
  { name: 'user_account_date', partialFilterExpression: { accountId: { $ne: null } } });

transactionSchema.index(
  { userId: 1, name: 'text', description: 'text', notes: 'text' },
  { name: 'transaction_search' },
);

transactionSchema.index(
  { userId: 1, clientId: 1 },
  {
    unique                : true,
    partialFilterExpression: { clientId: { $type: 'string' } },
    name                  : 'uniq_transaction_client_id',
  },
);

export const Transaction = mongoose.model('Transaction', transactionSchema);
