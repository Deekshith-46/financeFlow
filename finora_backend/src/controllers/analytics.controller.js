import * as analytics from '../services/analytics.service.js';

export async function dashboard(req, res) {
  res.json({ data: await analytics.dashboard(req.auth.userId) });
}

export async function summary(req, res) {
  const { from, to } = req.validated.query;
  res.json({ data: await analytics.summary(req.auth.userId, from, to) });
}

export async function incomeDistribution(req, res) {
  const { from, to } = req.validated.query;
  res.json({ data: await analytics.distribution(req.auth.userId, 'INCOME', from, to) });
}

export async function expenseDistribution(req, res) {
  const { from, to } = req.validated.query;
  res.json({ data: await analytics.distribution(req.auth.userId, 'EXPENSE', from, to) });
}

export async function cashflow(req, res) {
  res.json({ data: await analytics.cashflow(req.auth.userId, req.validated.query.period) });
}

export async function monthlyComparison(req, res) {
  const rawMonth = req.validated.query.month;
  const month = rawMonth ? new Date(`${rawMonth}-01T00:00:00.000Z`) : new Date();
  res.json({ data: await analytics.monthlyComparison(req.auth.userId, month) });
}

export async function topExpenses(req, res) {
  const { from, to, limit } = req.validated.query;
  res.json({ data: await analytics.topExpenses(req.auth.userId, from, to, limit) });
}
