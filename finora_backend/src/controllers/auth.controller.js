import * as authService from '../services/auth.service.js';

export async function register(req, res) {
  const session = await authService.register(req.body);
  res.status(201).json({ data: session });
}

export async function login(req, res) {
  const session = await authService.login(req.body.identifier, req.body.password);
  res.json({ data: session });
}

export async function refresh(req, res) {
  const session = await authService.rotateRefreshToken(req.body.refreshToken);
  res.json({ data: session });
}

export async function logout(req, res) {
  await authService.revokeRefreshToken(req.body.refreshToken);
  res.status(204).end();
}

export async function me(req, res) {
  res.json({ data: await authService.getProfile(req.auth.userId) });
}

export async function updateMe(req, res) {
  res.json({ data: await authService.updateProfile(req.auth.userId, req.body) });
}

export async function changePassword(req, res) {
  const session = await authService.changePassword(
    req.auth.userId,
    req.body.currentPassword,
    req.body.newPassword,
  );
  res.json({ data: session });
}

export async function deleteMe(req, res) {
  await authService.deleteAccount(req.auth.userId);
  res.status(204).end();
}
