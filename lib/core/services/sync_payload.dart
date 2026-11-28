Map<String, Object?> syncCategoryPayload(Map<dynamic, dynamic> record) => {
  'name'          : record['name'],
  'iconCodePoint' : record['iconCodePoint'],
  'colorValue'    : record['colorValue'],
  'isDefault'     : record['isDefault'] ?? false,
  'defaultKey'    : record['defaultKey'],
};

/// Builds the sync push payload for an income or expense transaction.
///
/// Phase 12: includes [accountClientId] and [accountSnapshotName] so the
/// server can resolve the account reference during cloud sync.
Map<String, Object?> syncTransactionPayload(
  Map<dynamic, dynamic> record,
  Map<dynamic, dynamic>? category,
) => {
  'categoryClientId'   : category == null
      ? record['categoryId']
      : category['clientId'] ??
            ((category['isDefault'] == true && category['defaultKey'] != null)
                ? '${category['type'] ?? 'income'}:${category['defaultKey']}'
                : category['id']),
  'categoryDefaultKey' : category?['defaultKey'],
  'categoryName'       : category?['name'],
  'name'               : record['name'],
  'amountMinorUnits'   : record['amountMinorUnits'],
  'currency'           : record['currency'] ?? 'INR',
  'date'               : record['date'],
  'description'        : record['description'] ?? '',
  'notes'              : record['notes']       ?? '',
  // Phase 12 — null for legacy transactions, populated for new ones.
  'accountClientId'    : record['accountClientId'],
  'accountServerId'    : record['accountServerId'],
  'accountSnapshotName': record['accountSnapshotName'],
};
