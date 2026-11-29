import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

export class WidgetDisplayConfig {
  smallMode: string = 'next';
  maxCourses: number = 3;
}

/** Local presentation preferences shared with the real form-extension process. */
export class WidgetDisplayPreference {
  private static readonly NAME: string = 'yunshu_time_widgets';
  private static readonly KEY: string = 'display_v1';

  private static validate(value: WidgetDisplayConfig): WidgetDisplayConfig {
    if (!value || !['next', 'list'].includes(value.smallMode) || !Number.isInteger(value.maxCourses) || value.maxCourses < 3 || value.maxCourses > 5) {
      throw new Error('桌面卡片设置无效，请重新选择显示模式和 3–5 门课程');
    }
    const result = new WidgetDisplayConfig(); result.smallMode = value.smallMode; result.maxCourses = value.maxCourses; return result;
  }

  static read(context: common.Context): WidgetDisplayConfig {
    preferences.removePreferencesFromCacheSync(context, { name: WidgetDisplayPreference.NAME });
    const store = preferences.getPreferencesSync(context, { name: WidgetDisplayPreference.NAME });
    const raw = store.getSync(WidgetDisplayPreference.KEY, '') as string;
    return raw ? WidgetDisplayPreference.validate(JSON.parse(raw) as WidgetDisplayConfig) : new WidgetDisplayConfig();
  }

  static async write(context: common.Context, value: WidgetDisplayConfig): Promise<void> {
    const checked = WidgetDisplayPreference.validate(value);
    const store = await preferences.getPreferences(context, { name: WidgetDisplayPreference.NAME });
    await store.put(WidgetDisplayPreference.KEY, JSON.stringify(checked)); await store.flush();
  }
}
