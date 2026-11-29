import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

/** The home presentation is local UI state, independent of shared course data. */
export class HomeViewPreference {
  static async read(context: common.UIAbilityContext): Promise<string> {
    const store = await preferences.getPreferences(context, { name: 'yunshu_time_ui' });
    const mode = await store.get('home_view', 'class');
    if (mode !== 'class' && mode !== 'exam') { throw new Error('首页视图设置无效，请重新选择课程或考试视图'); }
    return mode as string;
  }

  static async write(context: common.UIAbilityContext, mode: string): Promise<void> {
    if (mode !== 'class' && mode !== 'exam') { throw new Error('请选择课程或考试视图'); }
    const store = await preferences.getPreferences(context, { name: 'yunshu_time_ui' });
    await store.put('home_view', mode); await store.flush();
  }
}
