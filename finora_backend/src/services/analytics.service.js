import { Types } from 'mongoose';
import { Transaction } from '../models/transaction.model.js';
import { Account } from '../models/account.model.js';
import { IncomeCategory } from '../models/income-category.model.js';
import { ExpenseCategory } from '../models/expense-category.model.js';
import { HttpError } from '../utils/http-error.js';

const asObjectId = (id) => new Types.ObjectId(id);
const startOfDay = (date) => new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
const startOfMonth = (date) => new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), 1));
const addMonths = (date, amount) => new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + amount, 1));

function totalsPipeline(userId, from, to) {
  const match = { userId: asObjectId(userId), deletedAt: null };
  if (from || to) {
    match.date = {};
    if (from) match.date.$gte = from;
    if (to) match.date.$lt = to;
  }
  return [
    { $match: match },
    { $group: {
      _id: null,
      incomeMinorUnits: { $sum: { $cond: [{ $eq: ['$type', 'INCOME'] }, '$amountMinorUnits', 0] } },
      expenseMinorUnits: { $sum: { $cond: [{ $eq: ['$type', 'EXPENSE'] }, '$amountMinorUnits', 0] } },
      incomeCount: { $sum: { $cond: [{ $eq: ['$type', 'INCOME'] }, 1, 0] } },
      expenseCount: { $sum: { $cond: [{ $eq: ['$type', 'EXPENSE'] }, 1, 0] } },
    } },
  ];
}

function shapeTotals(row = {}) {
  const incomeMinorUnits = row.incomeMinorUnits ?? 0;
  const expenseMinorUnits = row.expenseMinorUnits ?? 0;
  return {
    incomeMinorUnits,
    expenseMinorUnits,
    netSavingsMinorUnits: incomeMinorUnits - expenseMinorUnits,
    savingsRate: incomeMinorUnits === 0 ? null : ((incomeMinorUnits - expenseMinorUnits) / incomeMinorUnits) * 100,
    incomeCount: row.incomeCount ?? 0,
    expenseCount: row.expenseCount ?? 0,
  };
}

export async function summary(userId, from, to) {
  const [row] = await Transaction.aggregate(totalsPipeline(userId, from, to));
  return shapeTotals(row);
}

export async function dashboard(userId, now = new Date()) {
  const today = startOfDay(now);
  const weekStart = new Date(today);
  const weekday = (today.getUTCDay() + 6) % 7;
  weekStart.setUTCDate(weekStart.getUTCDate() - weekday);
  const monthStart = startOfMonth(now);
  const yearStart = new Date(Date.UTC(now.getUTCFullYear(), 0, 1));
  const [lifetime, todayTotals, weekTotals, monthTotals, yearTotals, recentTransactions, accounts, accountFlows] = await Promise.all([
    summary(userId),
    summary(userId, today, new Date(today.getTime() + 86_400_000)),
    summary(userId, weekStart, new Date(weekStart.getTime() + 7 * 86_400_000)),
    summary(userId, monthStart, addMonths(monthStart, 1)),
    summary(userId, yearStart, new Date(Date.UTC(now.getUTCFullYear() + 1, 0, 1))),
    Transaction.find({ userId: asObjectId(userId), deletedAt: null }).sort({ date: -1, _id: -1 }).limit(10).lean(),
    Account.find({ userId: asObjectId(userId), deletedAt: null }).sort({ createdAt: 1 }).lean(),
    Transaction.aggregate([
      { $match: { userId: asObjectId(userId), deletedAt: null, accountId: { $ne: null } } },
      {
        $group: {
          _id: '$accountId',
          totalIncomeMinorUnits: { $sum: { $cond: [{ $eq: ['$type', 'INCOME'] }, '$amountMinorUnits', 0] } },
          totalExpenseMinorUnits: { $sum: { $cond: [{ $eq: ['$type', 'EXPENSE'] }, '$amountMinorUnits', 0] } },
          incomeCount: { $sum: { $cond: [{ $eq: ['$type', 'INCOME'] }, 1, 0] } },
          expenseCount: { $sum: { $cond: [{ $eq: ['$type', 'EXPENSE'] }, 1, 0] } },
        },
      },
    ]),
  ]);

  const flowByAccountId = new Map(accountFlows.map((f) => [f._id.toString(), f]));
  const combinedBalanceByCurrency = {};
  const accountsSummary = accounts.map((acc) => {
    const flow = flowByAccountId.get(acc._id.toString());
    const totalIncomeMinorUnits = flow?.totalIncomeMinorUnits ?? 0;
    const totalExpenseMinorUnits = flow?.totalExpenseMinorUnits ?? 0;
    const transfersInMinorUnits = 0;
    const transfersOutMinorUnits = 0;
    const adjustmentsMinorUnits = 0;
    const currentBalanceMinorUnits =
      totalIncomeMinorUnits
      + transfersInMinorUnits
      - totalExpenseMinorUnits
      - transfersOutMinorUnits
      + adjustmentsMinorUnits;
    if (!acc.isArchived) {
      combinedBalanceByCurrency[acc.currency] =
        (combinedBalanceByCurrency[acc.currency] ?? 0) + currentBalanceMinorUnits;
    }
    return {
      accountId: acc._id.toString(),
      accountName: acc.accountName,
      accountType: acc.accountType,
      currency: acc.currency,
      isArchived: acc.isArchived,
      totalIncomeMinorUnits,
      totalExpenseMinorUnits,
      transfersInMinorUnits,
      transfersOutMinorUnits,
      adjustmentsMinorUnits,
      currentBalanceMinorUnits,
      incomeCount: flow?.incomeCount ?? 0,
      expenseCount: flow?.expenseCount ?? 0,
    };
  });

  return {
    lifetime,
    today: todayTotals,
    thisWeek: weekTotals,
    thisMonth: monthTotals,
    thisYear: yearTotals,
    recentTransactions,
    accountsSummary,
    combinedBalanceByCurrency,
  };
}

export async function distribution(userId, type, from, to) {
  const categoryModel = type === 'INCOME' ? IncomeCategory : ExpenseCategory;
  const match = { userId: asObjectId(userId), type, deletedAt: null };
  if (from || to) {
    match.date = {};
    if (from) match.date.$gte = from;
    if (to) match.date.$lt = to;
  }
  const [categories, totals, grouped] = await Promise.all([
    categoryModel.find({ userId }).sort({ isDefault: -1, name: 1 }).lean(),
    summary(userId, from, to),
    Transaction.aggregate([
      { $match: match },
      { $group: { _id: '$categoryId', totalMinorUnits: { $sum: '$amountMinorUnits' }, transactionCount: { $sum: 1 } } },
    ]),
  ]);
  const groupedById = new Map(grouped.map((item) => [item._id.toString(), item]));
  const total = type === 'INCOME' ? totals.incomeMinorUnits : totals.expenseMinorUnits;
  return categories.map((category) => {
    const data = groupedById.get(category._id.toString());
    const amount = data?.totalMinorUnits ?? 0;
    return {
      category,
      totalMinorUnits: amount,
      transactionCount: data?.transactionCount ?? 0,
      percentage: total === 0 ? 0 : (amount / total) * 100,
    };
  }).sort((a, b) => b.totalMinorUnits - a.totalMinorUnits);
}

export async function cashflow(userId, period = 'monthly', now = new Date()) {
  const starts = [];
  let unit;
  if (period === 'weekly') {
    unit = 'day';
    const today = startOfDay(now);
    for (let offset = 6; offset >= 0; offset--) starts.push(new Date(today.getTime() - offset * 86_400_000));
  } else if (period === 'monthly') {
    unit = 'month';
    for (let offset = 11; offset >= 0; offset--) starts.push(addMonths(startOfMonth(now), -offset));
  } else if (period === 'quarterly') {
    unit = 'quarter';
    const quarterStartMonth = Math.floor(now.getUTCMonth() / 3) * 3;
    const currentQuarter = new Date(Date.UTC(now.getUTCFullYear(), quarterStartMonth, 1));
    for (let offset = 3; offset >= 0; offset--) starts.push(addMonths(currentQuarter, -3 * offset));
  } else if (period === 'yearly') {
    unit = 'month';
    for (let month = 0; month < 12; month++) starts.push(new Date(Date.UTC(now.getUTCFullYear(), month, 1)));
  } else {
    throw new HttpError(400, 'INVALID_PERIOD', 'Period must be weekly, monthly, quarterly or yearly.');
  }
  const from = starts[0];
  const end = period === 'weekly'
    ? new Date(starts.at(-1).getTime() + 86_400_000)
    : period === 'quarterly'
      ? addMonths(starts.at(-1), 3)
      : period === 'yearly'
        ? new Date(Date.UTC(now.getUTCFullYear() + 1, 0, 1))
        : addMonths(starts.at(-1), 1);
  const grouped = await Transaction.aggregate([
    { $match: { userId: asObjectId(userId), deletedAt: null, date: { $gte: from, $lt: end } } },
    { $group: {
      _id: { $dateTrunc: { date: '$date', unit, ...(unit === 'quarter' ? { binSize: 1 } : {}), timezone: 'UTC' } },
      incomeMinorUnits: { $sum: { $cond: [{ $eq: ['$type', 'INCOME'] }, '$amountMinorUnits', 0] } },
      expenseMinorUnits: { $sum: { $cond: [{ $eq: ['$type', 'EXPENSE'] }, '$amountMinorUnits', 0] } },
    } },
  ]);
  const groupedByStart = new Map(grouped.map((item) => [new Date(item._id).toISOString(), item]));
  return starts.map((start, index) => {
    const match = groupedByStart.get(start.toISOString());
    return {
      start,
      label: period === 'weekly' ? start.toISOString().slice(0, 10)
        : period === 'quarterly' ? `Q${Math.floor(start.getUTCMonth() / 3) + 1} ${start.getUTCFullYear()}`
          : start.toISOString().slice(0, 7),
      incomeMinorUnits: match?.incomeMinorUnits ?? 0,
      expenseMinorUnits: match?.expenseMinorUnits ?? 0,
      netSavingsMinorUnits: (match?.incomeMinorUnits ?? 0) - (match?.expenseMinorUnits ?? 0),
      index,
    };
  });
}

export async function monthlyComparison(userId, monthStart) {
  const start = startOfMonth(monthStart);
  const previousStart = addMonths(start, -1);
  const nextStart = addMonths(start, 1);
  const [current, previous] = await Promise.all([
    summary(userId, start, nextStart),
    summary(userId, previousStart, start),
  ]);
  return { month: start, current, previous };
}

export async function topExpenses(userId, from, to, limit = 5) {
  const match = { userId: asObjectId(userId), type: 'EXPENSE', deletedAt: null };
  if (from || to) {
    match.date = {};
    if (from) match.date.$gte = from;
    if (to) match.date.$lt = to;
  }
  const [categories, groups] = await Promise.all([
    ExpenseCategory.find({ userId }).lean(),
    Transaction.aggregate([
      { $match: match },
      { $group: { _id: '$categoryId', totalMinorUnits: { $sum: '$amountMinorUnits' }, transactionCount: { $sum: 1 } } },
      { $sort: { totalMinorUnits: -1 } },
      { $limit: limit },
    ]),
  ]);
  const categoryById = new Map(categories.map((item) => [item._id.toString(), item]));
  const total = groups.reduce((sum, item) => sum + item.totalMinorUnits, 0);
  return groups.map((item) => ({
    category: categoryById.get(item._id.toString()),
    totalMinorUnits: item.totalMinorUnits,
    transactionCount: item.transactionCount,
    percentageOfTopCategories: total ? item.totalMinorUnits / total * 100 : 0,
  }));
}
