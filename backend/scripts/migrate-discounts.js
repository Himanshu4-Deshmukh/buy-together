require('dotenv').config();
const mongoose = require('mongoose');

const actionMap = {
  CREATE: 'created',
  UPDATE: 'edited',
  DELETE: 'deleted',
  created: 'created',
  edited: 'edited',
  switched_off: 'switched_off',
  switched_on: 'switched_on',
  deleted: 'deleted',
};

async function migrateCollection(db, sourceName, targetName, transform) {
  const source = db.collection(sourceName);
  const exists = await db.listCollections({ name: sourceName }).hasNext();
  if (!exists) return 0;

  let count = 0;
  for await (const row of source.find({})) {
    const migrated = transform(row);
    const { _id, ...fields } = migrated;
    await db.collection(targetName).updateOne(
      { _id },
      { $setOnInsert: fields },
      { upsert: true },
    );
    count += 1;
  }
  return count;
}

async function main() {
  const uri = process.env.MONGODB_URI;
  if (!uri) throw new Error('MONGODB_URI is required');
  await mongoose.connect(uri);
  try {
    const db = mongoose.connection.db;
    const discounts = await migrateCollection(db, 'construction_discounts', 'discounts', (row) => ({
      _id: row._id,
      scope: (row.scope ?? row.scope_type).toLowerCase(),
      category_id: row.category_id,
      brand_id: row.brand_id,
      type: (row.type ?? row.discount_type).toLowerCase(),
      value: row.value,
      period: (row.period ?? row.period_type).toLowerCase(),
      start_at: row.start_at,
      end_at: row.end_at,
      active: row.active ?? row.is_active ?? true,
      created_by: row.created_by ?? 'legacy-migration',
      created_at: row.created_at ?? row.createdAt ?? new Date(),
      updated_at: row.updated_at ?? row.updatedAt ?? row.created_at ?? row.createdAt ?? new Date(),
    }));
    const history = await migrateCollection(db, 'construction_discount_history', 'discount_history', (row) => ({
      _id: row._id,
      discount_id: row.discount_id,
      action: actionMap[row.action] ?? 'edited',
      actor: row.actor ?? row.actor_name ?? row.actor_id ?? 'legacy-migration',
      before: row.before ?? (row.action === 'DELETE' ? row.snapshot : undefined),
      after: row.after ?? (row.action === 'DELETE' ? undefined : row.snapshot),
      at: row.at ?? row.createdAt ?? new Date(),
    }));
    console.log(`Migrated ${discounts} discounts and ${history} history records.`);
  } finally {
    await mongoose.disconnect();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
