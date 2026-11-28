import { UserSettings } from '../models/user-settings.model.js';
import { HttpError } from '../utils/http-error.js';

export async function getSettings(req, res) {
  const settings = await UserSettings.findOne({ userId: req.auth.userId }).lean();
  if (!settings) throw new HttpError(404, 'SETTINGS_NOT_FOUND', 'User settings not found.');
  res.json({ data: settings });
}

export async function updateSettings(req, res) {
  const update = { ...req.body };
  if (update.security) {
    update.security = Object.fromEntries(
      Object.entries(update.security).map(([key, value]) => [`security.${key}`, value]),
    );
  }
  const settings = await UserSettings.findOneAndUpdate(
    { userId: req.auth.userId },
    { $set: update },
    { new: true, upsert: true, runValidators: true, setDefaultsOnInsert: true },
  ).lean();
  res.json({ data: settings });
}
