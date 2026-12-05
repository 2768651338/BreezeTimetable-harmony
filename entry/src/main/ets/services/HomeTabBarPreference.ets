import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

/**
 * 底部「上课 / 考试」切换栏的可见性。
 *
 * 与 HomeViewPreference 共用 yunshu_time_ui 这个本地偏好库，但不进入
 * AppData/Settings：收起的切换栏是单机 UI 习惯，不应该跟着云同步、
 * 分享快照一起流动（SnapshotCodec 会逐字段重建 Settings，放进去反而丢）。
 */
export class HomeTabBarPreference {
  /** 默认可见；读取失败时也返回 true，避免一次读盘失败就把切换栏藏掉。 */
  static async read(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const store = await preferences.getPreferences(context, { name: 'yunshu_time_ui' });
      const value = await store.get('home_tab_bar_visible', true);
      return value !== false;
    } catch (_) {
      return true;
    }
  }

  static async write(context: common.UIAbilityContext, visible: boolean): Promise<void> {
    const store = await preferences.getPreferences(context, { name: 'yunshu_time_ui' });
    await store.put('home_tab_bar_visible', visible);
    await store.flush();
  }
}
