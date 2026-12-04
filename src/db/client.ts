import * as SQLite from 'expo-sqlite';
import { MIGRATIONS } from './schema';

// The change listener lets the watch link republish after any write, without each feature knowing a watch exists.
export const db = SQLite.openDatabaseSync('knowme.db', { enableChangeListener: true });

/** Calls `listener` after any row is inserted, updated, or deleted. Returns the function that stops it. */
export function onDbChange(listener: () => void): () => void {
  const sub = SQLite.addDatabaseChangeListener(listener);
  return () => sub.remove();
}

/** Runs pending migrations. Safe to call on every launch. */
export function migrate(): void {
  db.execSync('PRAGMA journal_mode = WAL; PRAGMA foreign_keys = ON;');
  const current = db.getFirstSync<{ user_version: number }>('PRAGMA user_version')?.user_version ?? 0;
  for (let v = current; v < MIGRATIONS.length; v++) {
    const sql = MIGRATIONS[v];
    if (sql === undefined) break;
    db.withTransactionSync(() => {
      db.execSync(sql);
      db.execSync(`PRAGMA user_version = ${v + 1}`);
    });
  }
}
