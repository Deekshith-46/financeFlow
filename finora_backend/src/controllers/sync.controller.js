import * as syncService from '../services/sync.service.js';

export async function push(req, res) {
  const result = await syncService.pushOperations(req.auth.userId, req.body.operations);
  res.json({ data: result });
}

export async function pull(req, res) {
  const result = await syncService.pullChanges(
    req.auth.userId,
    req.validated.query.cursor,
    req.validated.query.limit,
  );
  res.json({ data: result });
}

export async function getStatus(req, res) {
  res.json({ data: await syncService.status(req.auth.userId) });
}
