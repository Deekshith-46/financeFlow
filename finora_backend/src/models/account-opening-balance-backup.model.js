import mongoose, { Schema } from 'mongoose';

/**
 * Recoverable backup of legacy opening-balance fields stripped during the
 * transaction-based balance migration.
 */
const accountOpeningBalanceBackupSchema = new Schema(
  {
    accountId: {
      type: Schema.Types.ObjectId,
      ref: 'Account',
      required: true,
      unique: true,
      index: true,
    },
    userId: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    accountName: { type: String, required: true },
    currency: { type: String, required: true, default: 'INR' },
    previousOpeningBalanceMinorUnits: { type: Number, required: true },
    previousOpeningBalanceDate: { type: Date, default: null },
    linkedIncomeCount: { type: Number, required: true, default: 0 },
    linkedExpenseCount: { type: Number, required: true, default: 0 },
    transactionCalculatedBalanceMinorUnits: { type: Number, required: true, default: 0 },
    previousReportedBalanceMinorUnits: { type: Number, required: true, default: 0 },
    migratedAt: { type: Date, required: true, default: () => new Date() },
  },
  { versionKey: false },
);

export const AccountOpeningBalanceBackup = mongoose.model(
  'AccountOpeningBalanceBackup',
  accountOpeningBalanceBackupSchema,
);
