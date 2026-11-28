import mongoose from 'mongoose';

const userSchema = new mongoose.Schema({
  username: { type: String, required: true, trim: true, minlength: 3, maxlength: 24 },
  usernameNormalized: { type: String, required: true, lowercase: true, trim: true },
  email: { type: String, required: true, lowercase: true, trim: true, maxlength: 254 },
  displayName: { type: String, required: true, trim: true, maxlength: 60 },
  passwordHash: { type: String, required: true, select: false },
  profileImageUrl: { type: String, default: null },
  isActive: { type: Boolean, default: true, index: true },
  passwordChangedAt: { type: Date, default: Date.now },
}, { timestamps: true, versionKey: false });

userSchema.index({ usernameNormalized: 1 }, { unique: true, name: 'uniq_username' });
userSchema.index({ email: 1 }, { unique: true, name: 'uniq_email' });

export const User = mongoose.model('User', userSchema);
