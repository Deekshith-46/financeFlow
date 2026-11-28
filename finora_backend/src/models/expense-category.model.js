import mongoose from 'mongoose';

const expenseCategorySchema = new mongoose.Schema({
  userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, immutable: true, index: true },
  name: { type: String, required: true, trim: true, minlength: 1, maxlength: 32 },
  normalizedName: { type: String, required: true, lowercase: true, trim: true },
  iconCodePoint: { type: Number, required: true, min: 0, max: 0x10ffff },
  colorValue: { type: Number, required: true, min: 0, max: 0xffffffff },
  isDefault: { type: Boolean, default: false },
  defaultKey: { type: String, default: null },
  clientId: { type: String, default: null },
  version: { type: Number, default: 1, min: 1 },
  deletedAt: { type: Date, default: null },
  lastOperationId: { type: String, default: null },
}, { timestamps: true, versionKey: false });

expenseCategorySchema.index({ userId: 1, normalizedName: 1 }, { unique: true, name: 'uniq_expense_category_name_per_user' });
expenseCategorySchema.index({ userId: 1, createdAt: 1 });
expenseCategorySchema.index({ userId: 1, clientId: 1 }, { unique: true, partialFilterExpression: { clientId: { $type: 'string' } }, name: 'uniq_expense_category_client_id' });

export const ExpenseCategory = mongoose.model('ExpenseCategory', expenseCategorySchema);
