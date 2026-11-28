import 'dotenv/config';
import { pathToFileURL } from 'node:url';
import { connectDatabase, disconnectDatabase } from '../config/database.js';
import { Account } from '../models/account.model.js';
import { Transaction } from '../models/transaction.model.js';
import { AccountOpeningBalanceBackup } from '../models/account-opening-balance-backup.model.js';

/**
 * Safely migrate existing MongoDB accounts from opening-balance seeding to
 * strictly transaction-based balances:
 *  1. Inspect all accounts still carrying legacy `openingBalanceMinorUnits`
 *     or `openingBalanceDate` fields.
 *  2. Aggregate linked INCOME/EXPENSE transactions for each account without
 *     creating fake transactions or deleting any historical record.
 *  3. Save a recoverable backup record in `accountopeningbalancebackups`.
 *  4. `$unset` `openingBalanceMinorUnits` and `openingBalanceDate` and bump
 *     account version for sync clients when a non-zero opening balance changed.
 *
 * Returns a structured report with per-account balance deltas.
 */
export async function migrateAccountsOpeningBalance({ userId = null } = {}) {
  const collection = Account.collection;
  const query = {
    $or: [
      { openingBalanceMinorUnits: { $exists: true } },
      { openingBalanceDate: { $exists: true } },
    ],
    ...(userId ? { userId } : {}),
  };

  const legacyDocs = await collection.find(query).toArray();
  const reportItems = [];
  let backedUpCount = 0;

  for (const doc of legacyDocs) {
    const prevOpening = Number.isSafeInteger(doc.openingBalanceMinorUnits)
      ? doc.openingBalanceMinorUnits
      : Number(doc.openingBalanceMinorUnits ?? 0);
    const prevDate = doc.openingBalanceDate ? new Date(doc.openingBalanceDate) : null;

    const [incomeAgg, expenseAgg] = await Promise.all([
      Transaction.aggregate([
        {
          $match: {
            userId: doc.userId,
            accountId: doc._id,
            deletedAt: null,
            type: 'INCOME',
          },
        },
        { $group: { _id: null, total: { $sum: '$amountMinorUnits' }, count: { $sum: 1 } } },
      ]),
      Transaction.aggregate([
        {
          $match: {
            userId: doc.userId,
            accountId: doc._id,
            deletedAt: null,
            type: 'EXPENSE',
          },
        },
        { $group: { _id: null, total: { $sum: '$amountMinorUnits' }, count: { $sum: 1 } } },
      ]),
    ]);

    const totalIncomeMinor = incomeAgg[0]?.total ?? 0;
    const linkedIncomeCount = incomeAgg[0]?.count ?? 0;
    const totalExpenseMinor = expenseAgg[0]?.total ?? 0;
    const linkedExpenseCount = expenseAgg[0]?.count ?? 0;
    const transactionCalculatedBalanceMinorUnits = totalIncomeMinor - totalExpenseMinor;
    const previousReportedBalanceMinorUnits =
      prevOpening + transactionCalculatedBalanceMinorUnits;

    await AccountOpeningBalanceBackup.updateOne(
      { accountId: doc._id },
      {
        $setOnInsert: {
          accountId: doc._id,
          userId: doc.userId,
          accountName: doc.accountName ?? 'Unnamed Account',
          currency: doc.currency ?? 'INR',
          previousOpeningBalanceMinorUnits: prevOpening,
          previousOpeningBalanceDate: prevDate,
          linkedIncomeCount,
          linkedExpenseCount,
          transactionCalculatedBalanceMinorUnits,
          previousReportedBalanceMinorUnits,
          migratedAt: new Date(),
        },
      },
      { upsert: true },
    );
    backedUpCount += 1;

    await collection.updateOne(
      { _id: doc._id },
      {
        $unset: {
          openingBalanceMinorUnits: '',
          openingBalanceDate: '',
        },
        ...(prevOpening !== 0 ? { $inc: { version: 1 } } : {}),
      },
    );

    if (prevOpening !== 0) {
      reportItems.push({
        accountId: doc._id.toString(),
        userId: doc.userId.toString(),
        accountName: doc.accountName ?? 'Unnamed Account',
        currency: doc.currency ?? 'INR',
        previousOpeningBalanceMinorUnits: prevOpening,
        previousReportedBalanceMinorUnits,
        newCalculatedBalanceMinorUnits: transactionCalculatedBalanceMinorUnits,
        deltaMinorUnits:
          transactionCalculatedBalanceMinorUnits - previousReportedBalanceMinorUnits,
        linkedIncomeCount,
        linkedExpenseCount,
      });
    }
  }

  return {
    inspectedCount: legacyDocs.length,
    backedUpCount,
    affectedNonZeroCount: reportItems.length,
    reportItems,
  };
}

if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  (async () => {
    const uri = process.env.MONGODB_URI;
    if (!uri) {
      throw new Error('MONGODB_URI environment variable is required.');
    }
    await connectDatabase(uri);
    const report = await migrateAccountsOpeningBalance();
    // eslint-disable-next-line no-console
    console.log(JSON.stringify(report, null, 2));
    await disconnectDatabase();
  })().catch(async (err) => {
    // eslint-disable-next-line no-console
    console.error('Migration failed:', err);
    await disconnectDatabase().catch(() => {});
    process.exit(1);
  });
}
