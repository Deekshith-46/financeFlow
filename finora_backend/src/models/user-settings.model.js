import mongoose from 'mongoose';

const userSettingsSchema = new mongoose.Schema({
  userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, immutable: true },
  currencyCode: { type: String, enum: ['INR', 'USD', 'GBP', 'EUR', 'AUD', 'CAD', 'AED', 'SGD', 'NZD', 'JPY', 'CHF'], default: 'INR' },
  themeMode: { type: String, enum: ['system', 'light', 'dark'], default: 'system' },
  dateFormat: { type: String, enum: ['dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd'], default: 'dd/MM/yyyy' },
  numberFormat: { type: String, enum: ['en_IN', 'en_US', 'en_GB', 'de_DE'], default: 'en_IN' },
  languageCode: { type: String, enum: ['en'], default: 'en' },
  security: {
    appLockEnabled: { type: Boolean, default: false },
    biometricEnabled: { type: Boolean, default: false },
  },
}, { timestamps: true, versionKey: false });

userSettingsSchema.index({ userId: 1 }, { unique: true, name: 'uniq_settings_per_user' });

export const UserSettings = mongoose.model('UserSettings', userSettingsSchema);
