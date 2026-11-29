import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { AuthSession } from '../model/Models';
import { AppEnvironment } from './AppEnvironment';

/** 用户凭据交给系统加密资产库，课表备份和普通首选项中均不包含 token。 */
export class SessionVault {
  private static alias(): Uint8Array { return new util.TextEncoder().encodeInto('breeze_timetable_session:' + AppEnvironment.API_BASE); }

  static async read(): Promise<AuthSession> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, SessionVault.alias());
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let records: asset.AssetMap[];
    try { records = await asset.query(query); }
    catch (err) {
      if ((err as BusinessError).code === 24000002) { return new AuthSession(); }
      throw new Error('系统凭据库暂不可用，请解锁设备后重新加载');
    }
    if (!records.length) { return new AuthSession(); }
    const bytes = records[0].get(asset.Tag.SECRET) as Uint8Array;
    const session = JSON.parse(util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(bytes)) as AuthSession;
    if (typeof session.token !== 'string' || !Number.isSafeInteger(session.uid) || session.uid <= 0 || typeof session.name !== 'string') { throw new Error('登录凭据异常，请重新登录'); }
    return session;
  }

  static async write(session: AuthSession): Promise<void> {
    const attributes: asset.AssetMap = new Map();
    attributes.set(asset.Tag.ALIAS, SessionVault.alias());
    if (!session.token) {
      try { await asset.remove(attributes); }
      catch (err) { if ((err as BusinessError).code !== 24000002) { throw new Error('退出登录时无法清除系统凭据，请重试'); } }
      return;
    }
    attributes.set(asset.Tag.SECRET, new util.TextEncoder().encodeInto(JSON.stringify(session)));
    attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_UNLOCKED);
    attributes.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    await asset.add(attributes);
  }
}
