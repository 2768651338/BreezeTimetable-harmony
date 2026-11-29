import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { image } from '@kit.ImageKit';
import { BackgroundSelection } from './BackgroundService';

export class BackgroundRecord {
  id: number = 0;
  value: string = '';
}

/** Local JPEG blobs stay outside timetable snapshots, cloud backups and sharing. */
export class BackgroundHistory {
  private static database: Promise<relationalStore.RdbStore> | undefined = undefined;
  private static queue: Promise<void> = Promise.resolve();

  private static open(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
    if (!BackgroundHistory.database) {
      BackgroundHistory.database = relationalStore.getRdbStore(context, {
        name: 'background-history.db', securityLevel: relationalStore.SecurityLevel.S2
      }).then(async (store: relationalStore.RdbStore): Promise<relationalStore.RdbStore> => {
        await store.executeSql('CREATE TABLE IF NOT EXISTS background_history (id INTEGER PRIMARY KEY AUTOINCREMENT, image BLOB NOT NULL UNIQUE, recency INTEGER NOT NULL)');
        return store;
      }).catch((error: Error): Promise<relationalStore.RdbStore> => {
        BackgroundHistory.database = undefined; throw error;
      });
    }
    return BackgroundHistory.database;
  }

  private static async nextOrder(store: relationalStore.RdbStore): Promise<number> {
    const rows = await store.querySql('SELECT COALESCE(MAX(recency), 0) + 1 AS next_order FROM background_history');
    try {
      if (!rows.goToFirstRow()) { throw new Error('背景历史暂不可用'); }
      const value = rows.getLong(rows.getColumnIndex('next_order'));
      if (!Number.isSafeInteger(value) || value <= 0) { throw new Error('背景历史排序无效'); }
      return value;
    } finally { rows.close(); }
  }

  private static async records(store: relationalStore.RdbStore): Promise<BackgroundRecord[]> {
    const rows = await store.querySql('SELECT id, image FROM background_history ORDER BY recency DESC, id DESC LIMIT 10');
    const result: BackgroundRecord[] = [];
    try {
      while (rows.goToNextRow()) {
        const record = new BackgroundRecord(); record.id = rows.getLong(rows.getColumnIndex('id'));
        const bytes = rows.getBlob(rows.getColumnIndex('image'));
        if (!Number.isSafeInteger(record.id) || record.id <= 0 || !bytes.length || bytes.length > 450000) { throw new Error('背景历史数据无效'); }
        record.value = 'data:image/jpeg;base64,' + await new util.Base64Helper().encodeToString(bytes);
        result.push(record);
      }
    } finally { rows.close(); }
    return result;
  }

  static async list(context: common.UIAbilityContext): Promise<BackgroundRecord[]> {
    await BackgroundHistory.queue;
    return BackgroundHistory.records(await BackgroundHistory.open(context));
  }

  static remember(context: common.UIAbilityContext, bytes: ArrayBuffer): Promise<BackgroundRecord[]> {
    if (!bytes.byteLength || bytes.byteLength > 450000) { return Promise.reject(new Error('背景历史图片大小无效')); }
    const captured = new Uint8Array(bytes.slice(0));
    const task = BackgroundHistory.queue.then(async (): Promise<BackgroundRecord[]> => {
      const store = await BackgroundHistory.open(context); store.beginTransaction();
      try {
        const recency = await BackgroundHistory.nextOrder(store);
        const existing = await store.querySql('SELECT id FROM background_history WHERE image = ? LIMIT 1', [captured]);
        let id = 0;
        try { if (existing.goToFirstRow()) { id = existing.getLong(existing.getColumnIndex('id')); } }
        finally { existing.close(); }
        if (id) { await store.update({ recency: recency }, new relationalStore.RdbPredicates('background_history').equalTo('id', id)); }
        else { await store.insert('background_history', { image: captured, recency: recency }); }
        await store.executeSql('DELETE FROM background_history WHERE id NOT IN (SELECT id FROM background_history ORDER BY recency DESC, id DESC LIMIT 10)');
        store.commit();
      } catch (error) { store.rollBack(); throw error as Error; }
      return BackgroundHistory.records(store);
    });
    BackgroundHistory.queue = task.then((): void => {}, (): void => {});
    return task;
  }

  static async get(context: common.UIAbilityContext, id: number): Promise<BackgroundSelection> {
    if (!Number.isSafeInteger(id) || id <= 0) { throw new Error('请选择有效的背景历史'); }
    await BackgroundHistory.queue; const store = await BackgroundHistory.open(context);
    const rows = await store.querySql('SELECT image FROM background_history WHERE id = ?', [id]);
    let bytes: Uint8Array;
    try {
      if (!rows.goToFirstRow()) { throw new Error('这张历史背景已移除，请重新选择'); }
      bytes = rows.getBlob(rows.getColumnIndex('image'));
    } finally { rows.close(); }
    if (!bytes.length || bytes.length > 450000) { throw new Error('历史背景已损坏，请重新从相册选择'); }
    const buffer = new ArrayBuffer(bytes.byteLength); new Uint8Array(buffer).set(bytes);
    const source = image.createImageSource(buffer); let pixels: image.PixelMap | undefined = undefined;
    try {
      const info = await source.getImageInfo();
      if (info.size.width <= 0 || info.size.height <= 0 || Math.max(info.size.width, info.size.height) > 1400) { throw new Error('历史背景尺寸无效，请重新从相册选择'); }
      pixels = await source.createPixelMap({ editable: false });
    } finally { try { if (pixels) { await pixels.release(); } } finally { await source.release(); } }
    const selected = new BackgroundSelection(); selected.bytes = buffer;
    selected.value = 'data:image/jpeg;base64,' + await new util.Base64Helper().encodeToString(bytes);
    return selected;
  }

  static remove(context: common.UIAbilityContext, id: number): Promise<BackgroundRecord[]> {
    if (!Number.isSafeInteger(id) || id <= 0) { return Promise.reject(new Error('请选择有效的背景历史')); }
    const task = BackgroundHistory.queue.then(async (): Promise<BackgroundRecord[]> => {
      const store = await BackgroundHistory.open(context);
      await store.delete(new relationalStore.RdbPredicates('background_history').equalTo('id', id));
      return BackgroundHistory.records(store);
    });
    BackgroundHistory.queue = task.then((): void => {}, (): void => {});
    return task;
  }
}
