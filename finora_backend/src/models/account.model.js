import mongoose from 'mongoose';

/**
 * Account model — precision-safe, soft-deleted, sync-ready.
 *
 * Balance rule (enforced in application layer, not here):
 *   currentBalance = SUM(income.amountMinorUnits WHERE accountId = this._id)
 *                  + SUM(transfers_in.amountMinorUnits WHERE toAccountId = this._id)
 *                  - SUM(expense.amountMinorUnits WHERE accountId = this._id)
 *                  - SUM(transfers_out.amountMinorUnits WHERE fromAccountId = this._id)
 *                  +/- SUM(adjustments.deltaMinorUnits WHERE accountId = this._id)
 *
 * Every account starts at zero; balances change only via recorded transactions.
 * Internal transfers are NEVER counted as income or expense.
 */

export const ACCOUNT_TYPES = [
  'SAVINGS',
  'CURRENT',
  'CASH_WALLET',
  'DIGITAL_WALLET',
  'INVESTMENT',
  'FIXED_DEPOSIT',
  'CUSTOM',
];

const accountSchema = new mongoose.Schema(
  {
    userId: {
      type    : mongoose.Schema.Types.ObjectId,
      ref     : 'User',
      required: true,
      immutable: true,
      index   : true,
    },
    // Stable cross-device identifier set by the Flutter client.
    clientId: { type: String, default: null },

    accountName: {
      type     : String,
      required : true,
      trim     : true,
      minlength: 1,
      maxlength: 60,
    },
    accountType: {
      type    : String,
      enum    : ACCOUNT_TYPES,
      required: true,
    },
    institutionName: {
      type    : String,
      default : '',
      trim    : true,
      maxlength: 80,
    },
    // Last 4 digits only — never store full account numbers.
    accountNumberLastFour: {
      type     : String,
      default  : null,
      match    : [/^\d{4}$/, 'accountNumberLastFour must be exactly 4 digits.'],
      validate : {
        validator: (v) => v === null || /^\d{4}$/.test(v),
        message  : 'accountNumberLastFour must be exactly 4 digits or null.',
      },
    },
    currency: {
      type     : String,
      required : true,
      uppercase: true,
      minlength: 3,
      maxlength: 3,
      default  : 'INR',
    },

    // Icon stored as Flutter iconCodePoint integer.
    iconCodePoint: {
      type   : Number,
      default: 0xe559, // Icons.account_balance_wallet_rounded
      min    : 0,
      max    : 0x10ffff,
    },
    // Color stored as 32-bit ARGB integer (Flutter Color.value).
    colorValue: {
      type   : Number,
      default: 0xFF6EADE5,
      min    : 0,
      max    : 0xffffffff,
    },

    description: { type: String, default: '', maxlength: 500 },
    notes      : { type: String, default: '', maxlength: 2000 },

    isActive  : { type: Boolean, default: true  },
    isArchived: { type: Boolean, default: false },

    // Sync metadata — mirrors the pattern used by Category and Transaction.
    version         : { type: Number, default: 1, min: 1 },
    deletedAt       : { type: Date,   default: null },
    lastOperationId : { type: String, default: null },
  },
  { timestamps: true, versionKey: false },
);

// ── Indexes ───────────────────────────────────────────────────────────────────

// All active accounts for a user ordered by creation.
accountSchema.index(
  { userId: 1, isArchived: 1, createdAt: 1 },
  { name: 'user_account_list' },
);

// Unique clientId per user (partial — only when clientId is a string).
accountSchema.index(
  { userId: 1, clientId: 1 },
  {
    unique                 : true,
    partialFilterExpression: { clientId: { $type: 'string' } },
    name                   : 'uniq_account_client_id',
  },
);

export const Account = mongoose.model('Account', accountSchema);
