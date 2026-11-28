import bcrypt from 'bcryptjs';
import mongoose from 'mongoose';
import { User } from '../models/user.model.js';
import { UserSettings } from '../models/user-settings.model.js';
import { IncomeCategory } from '../models/income-category.model.js';
import { ExpenseCategory } from '../models/expense-category.model.js';
import { Transaction } from '../models/transaction.model.js';
import { RefreshToken } from '../models/refresh-token.model.js';
import { env } from '../config/env.js';
import { HttpError } from '../utils/http-error.js';
import { createAccessToken, createRefreshToken, hashRefreshToken, refreshExpiry } from '../utils/tokens.js';

const incomeDefaults = [
  ['Salary', 0xe8f9, 0xffffb49f], ['Freelance', 0xe30a, 0xffdcebff],
  ['Business', 0xe0af, 0xffe9e2ff], ['Investments', 0xe8e5, 0xffddf3e8],
  ['Sponsorship', 0xe8d8, 0xfff9dfeb], ['Rental Income', 0xe3af, 0xfffff0d9],
  ['Other Income', 0xe8e4, 0xffa8dcc3],
];
const expenseDefaults = [
  ['Education', 0xe80c, 0xffe9e2ff], ['University Fees', 0xe84f, 0xffdcebff],
  ['Visa Fees', 0xe539, 0xfff9dfeb], ['Accommodation', 0xe88a, 0xffffb49f],
  ['Shopping', 0xe59c, 0xfff8dce8], ['Travel', 0xe539, 0xffddf3e8],
  ['Food', 0xe56c, 0xfffff0d9], ['Transportation', 0xe1d7, 0xffe8f2ff],
  ['Healthcare', 0xe3f3, 0xffe8f6ec], ['Bills & Utilities', 0xe8b0, 0xffe9e2ff],
  ['Entertainment', 0xe40f, 0xfff9dfeb], ['Personal Expenses', 0xe7fd, 0xffffb49f],
  ['Subscriptions', 0xe2e7, 0xffdcebff], ['Family Expenses', 0xe7ef, 0xffddf3e8],
  ['Other Expenses', 0xe5c3, 0xfff8dce8],
];

const publicUser = (user) => ({
  id: user.id ?? user._id.toString(),
  username: user.username,
  email: user.email,
  displayName: user.displayName,
  profileImageUrl: user.profileImageUrl,
  createdAt: user.createdAt,
  updatedAt: user.updatedAt,
});

async function createSession(user) {
  const refreshToken = createRefreshToken();
  const refreshRecord = await RefreshToken.create({
    userId: user._id,
    tokenHash: hashRefreshToken(refreshToken),
    expiresAt: refreshExpiry(),
  });
  return {
    user: publicUser(user),
    accessToken: createAccessToken(user),
    accessTokenType: 'Bearer',
    expiresIn: env.ACCESS_TOKEN_TTL,
    refreshToken,
    refreshExpiresAt: refreshRecord.expiresAt,
  };
}

export async function register(input) {
  const username = input.username.trim();
  const usernameNormalized = username.toLowerCase();
  const email = input.email.trim().toLowerCase();
  const passwordHash = await bcrypt.hash(input.password, env.BCRYPT_ROUNDS);

  let user;
  try {
    const session = await mongoose.startSession();
    try {
      await session.withTransaction(async () => {
        [user] = await User.create([{
          username,
          usernameNormalized,
          email,
          displayName: input.displayName?.trim() || username,
          passwordHash,
        }], { session });
        await UserSettings.create([{ userId: user._id }], { session });
        await IncomeCategory.insertMany(incomeDefaults.map(([name, iconCodePoint, colorValue]) => ({
          userId: user._id, name, normalizedName: name.toLowerCase(), iconCodePoint, colorValue,
          isDefault: true, defaultKey: name.toLowerCase().replaceAll(' ', '_'),
          clientId: `income:${name.toLowerCase().replaceAll(' ', '_')}`,
        })), { session });
        await ExpenseCategory.insertMany(expenseDefaults.map(([name, iconCodePoint, colorValue]) => ({
          userId: user._id, name, normalizedName: name.toLowerCase(), iconCodePoint, colorValue,
          isDefault: true, defaultKey: name.toLowerCase().replaceAll(' ', '_'),
          clientId: `expense:${name.toLowerCase().replaceAll(' ', '_')}`,
        })), { session });
      });
    } finally {
      await session.endSession();
    }
  } catch (error) {
    if (!(error?.message ?? '').includes('retryable writes') && !(error?.message ?? '').includes('transactions')) {
      throw error;
    }
    user = await User.create({
      username,
      usernameNormalized,
      email,
      displayName: input.displayName?.trim() || username,
      passwordHash,
    });
    await UserSettings.create({ userId: user._id });
    await IncomeCategory.insertMany(incomeDefaults.map(([name, iconCodePoint, colorValue]) => ({
      userId: user._id, name, normalizedName: name.toLowerCase(), iconCodePoint, colorValue,
      isDefault: true, defaultKey: name.toLowerCase().replaceAll(' ', '_'),
      clientId: `income:${name.toLowerCase().replaceAll(' ', '_')}`,
    })));
    await ExpenseCategory.insertMany(expenseDefaults.map(([name, iconCodePoint, colorValue]) => ({
      userId: user._id, name, normalizedName: name.toLowerCase(), iconCodePoint, colorValue,
      isDefault: true, defaultKey: name.toLowerCase().replaceAll(' ', '_'),
      clientId: `expense:${name.toLowerCase().replaceAll(' ', '_')}`,
    })));
  }
  return createSession(user);
}

export async function login(identifier, password) {
  const normalized = identifier.trim().toLowerCase();
  const user = await User.findOne({
    isActive: true,
    $or: [{ usernameNormalized: normalized }, { email: normalized }],
  }).select('+passwordHash');
  const matches = user && await bcrypt.compare(password, user.passwordHash);
  if (!matches) throw new HttpError(401, 'INVALID_CREDENTIALS', 'Incorrect username/email or password.');
  return createSession(user);
}

export async function rotateRefreshToken(rawToken) {
  const now = new Date();
  const oldToken = await RefreshToken.findOneAndUpdate(
    { tokenHash: hashRefreshToken(rawToken), revokedAt: null, expiresAt: { $gt: now } },
    { $set: { revokedAt: now } },
    { new: true },
  );
  if (!oldToken) throw new HttpError(401, 'INVALID_REFRESH_TOKEN', 'The refresh token is invalid, expired or already used.');

  const user = await User.findOne({ _id: oldToken.userId, isActive: true });
  if (!user) throw new HttpError(401, 'INVALID_REFRESH_TOKEN', 'The account is unavailable.');
  const session = await createSession(user);
  const nextRecord = await RefreshToken.findOne({ tokenHash: hashRefreshToken(session.refreshToken) }).select('_id');
  await RefreshToken.updateOne({ _id: oldToken._id }, { $set: { replacedByTokenId: nextRecord?._id ?? null } });
  return session;
}

export async function revokeRefreshToken(rawToken) {
  await RefreshToken.updateOne(
    { tokenHash: hashRefreshToken(rawToken), revokedAt: null },
    { $set: { revokedAt: new Date() } },
  );
}

export async function getProfile(userId) {
  const user = await User.findOne({ _id: userId, isActive: true });
  if (!user) throw new HttpError(404, 'USER_NOT_FOUND', 'Account not found.');
  const settings = await UserSettings.findOne({ userId }).lean();
  return { ...publicUser(user), settings };
}

export async function updateProfile(userId, changes) {
  const update = { ...changes };
  if (update.username) {
    update.username = update.username.trim();
    update.usernameNormalized = update.username.toLowerCase();
    const taken = await User.findOne({
      usernameNormalized: update.usernameNormalized,
      _id: { $ne: userId },
    }).lean();
    if (taken) {
      throw new HttpError(409, 'USERNAME_TAKEN', 'That username is already registered.');
    }
  }
  if (update.email) update.email = update.email.toLowerCase();
  const user = await User.findOneAndUpdate(
    { _id: userId, isActive: true },
    { $set: update },
    { new: true, runValidators: true },
  );
  if (!user) throw new HttpError(404, 'USER_NOT_FOUND', 'Account not found.');
  const settings = await UserSettings.findOne({ userId }).lean();
  return { ...publicUser(user), settings };
}

export async function changePassword(userId, currentPassword, newPassword) {
  const user = await User.findOne({ _id: userId, isActive: true }).select('+passwordHash');
  if (!user || !(await bcrypt.compare(currentPassword, user.passwordHash))) {
    throw new HttpError(401, 'INVALID_CURRENT_PASSWORD', 'Current password is incorrect.');
  }
  user.passwordHash = await bcrypt.hash(newPassword, env.BCRYPT_ROUNDS);
  user.passwordChangedAt = new Date();
  await user.save();
  await RefreshToken.updateMany({ userId, revokedAt: null }, { $set: { revokedAt: new Date() } });
  const [session, settings] = await Promise.all([
    createSession(user),
    UserSettings.findOne({ userId }).lean(),
  ]);
  return {
    ...session,
    user: { ...session.user, settings },
  };
}

export async function deleteAccount(userId) {
  const session = await mongoose.startSession();
  try {
    try {
      await session.withTransaction(async () => {
        const user = await User.findOne({ _id: userId, isActive: true }).session(session);
        if (!user) throw new HttpError(404, 'USER_NOT_FOUND', 'Account not found.');
        await UserSettings.deleteMany({ userId }, { session });
        await IncomeCategory.deleteMany({ userId }, { session });
        await ExpenseCategory.deleteMany({ userId }, { session });
        await Transaction.deleteMany({ userId }, { session });
        await RefreshToken.deleteMany({ userId }, { session });
        await User.deleteOne({ _id: userId }, { session });
      });
    } catch (error) {
      if (!(error?.message ?? '').includes('retryable writes') && !(error?.message ?? '').includes('transactions')) {
        throw error;
      }
      const user = await User.findOne({ _id: userId, isActive: true });
      if (!user) throw new HttpError(404, 'USER_NOT_FOUND', 'Account not found.');
      await UserSettings.deleteMany({ userId });
      await IncomeCategory.deleteMany({ userId });
      await ExpenseCategory.deleteMany({ userId });
      await Transaction.deleteMany({ userId });
      await RefreshToken.deleteMany({ userId });
      await User.deleteOne({ _id: userId });
    }
  } finally {
    await session.endSession();
  }
}
