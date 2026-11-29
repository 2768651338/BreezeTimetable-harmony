import { common, Want } from '@kit.AbilityKit';
import { FormExtensionAbility, formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppData, dateText, defaultData } from '../model/Models';
import { CourseOccurrence, courseOccurrences } from '../services/ReminderService';
import { WidgetDisplayPreference } from '../services/WidgetDisplayPreference';

class CardCourse {
  key: string = '';
  name: string = '';
  time: string = '';
  start: string = '';
  location: string = '';
}

class TimetableCardData {
  heading: string = '今日课表';
  dateLabel: string = '';
  todayCount: number = 0;
  courses: CardCourse[] = [];
  smallCourses: CardCourse[] = [];
  nextName: string = '暂无后续课程';
  nextDetail: string = '';
  status: string = '打开晚风课表添加课程';
  updated: string = '';
  dark: boolean = false;
  smallMode: string = 'next';
  smallNextName: string = '';
  smallNextDetail: string = '';
  smallNextLabel: string = '下一节课';
}

export default class TimetableFormAbility extends FormExtensionAbility {
  private static readonly PREFS_NAME: string = 'yunshu_time_native';
  private static readonly IDS_PREFS_NAME: string = 'yunshu_time_native_form_ids';
  private static readonly IDS_KEY: string = 'timetable_form_ids_v1';
  private static queue: Promise<void> = Promise.resolve();

  private static buildData(context: common.Context, data: AppData): TimetableCardData {
    const card = new TimetableCardData();
    const display = WidgetDisplayPreference.read(context); card.smallMode = display.smallMode;
    const now = new Date();
    card.dateLabel = `${now.getMonth() + 1}月${now.getDate()}日`;
    card.updated = `${now.getHours().toString().padStart(2, '0')}:${now.getMinutes().toString().padStart(2, '0')} 更新`;
    card.dark = data.settings.themeMode === 'dark' ||
      (data.settings.themeMode === 'system' && context.resourceManager.getConfigurationSync().colorMode === 0);
    if (!data.settings.startDate) {
      card.status = '打开应用设置开学日期';
      return card;
    }
    const occurrences = courseOccurrences(data);
    const today = occurrences.filter((item: CourseOccurrence): boolean => dateText(new Date(item.startTime)) === dateText(now));
    card.todayCount = today.length;
    const remaining = today.filter((item: CourseOccurrence): boolean => item.endTime > now.getTime());
    // Match Android: a complete ordered today list, six rows on the wide card;
    // the local 3-5 preference controls only the small list.
    card.courses = today.slice(0, 6).map((item: CourseOccurrence): CardCourse => {
      const row = new CardCourse();
      row.key = `${item.course.id}:${item.startTime}`;
      row.name = item.course.name;
      row.time = `${item.startText}–${item.endText}`;
      row.start = item.startText;
      row.location = data.settings.showLocation ? item.course.location : '';
      return row;
    });
    card.smallCourses = card.courses.slice(0, display.maxCourses);
    const ongoing = today.find((item: CourseOccurrence): boolean => item.startTime <= now.getTime() && item.endTime > now.getTime());
    const smallNext = ongoing || today.find((item: CourseOccurrence): boolean => item.startTime > now.getTime());
    if (smallNext) {
      card.smallNextName = smallNext.course.name;
      card.smallNextDetail = `${smallNext.startText}–${smallNext.endText}${data.settings.showLocation && smallNext.course.location ? ' · ' + smallNext.course.location : ''}`;
      card.smallNextLabel = ongoing ? '正在上课' : '下一节课';
    }
    const next = occurrences.find((item: CourseOccurrence): boolean => item.startTime > now.getTime());
    if (next) {
      card.nextName = next.course.name;
      const day = new Date(next.startTime);
      const prefix = dateText(day) === dateText(now) ? '今天' : `${day.getMonth() + 1}月${day.getDate()}日`;
      card.nextDetail = `${prefix} ${next.startText}${data.settings.showLocation && next.course.location ? ' · ' + next.course.location : ''}`;
    }
    card.status = ongoing ? `正在上课：${ongoing.course.name}` :
      (today.length ? (remaining.length ? `今日 ${today.length} 堂课` : '今日课程已结束') : '今天没有课程');
    return card;
  }

  private static readData(context: common.Context): TimetableCardData {
    try {
      // FormExtensionContext is a Context, not a UIAbilityContext. Do not call AppStore.open with a cast.
      // This read path runs in the form extension process. Foreground refreshes supply data directly below.
      preferences.removePreferencesFromCacheSync(context, { name: TimetableFormAbility.PREFS_NAME });
      const prefs = preferences.getPreferencesSync(context, { name: TimetableFormAbility.PREFS_NAME });
      const raw = prefs.getSync('data', '') as string;
      const data = raw ? JSON.parse(raw) as AppData : defaultData();
      if (data.schemaVersion !== 1 || !Array.isArray(data.courses) || !Array.isArray(data.templates) || !data.settings) {
        throw new Error('本地课表数据异常');
      }
      return TimetableFormAbility.buildData(context, data);
    } catch (error) {
      hilog.error(0x0000, 'YunshuForm', 'read course data failed: %{public}s', (error as Error).message);
      const card = new TimetableCardData();
      card.status = '课表读取失败，请打开应用检查';
      return card;
    }
  }

  private static async remember(context: common.Context, id: string, remove: boolean): Promise<void> {
    // Never flush a cached copy of the AppStore data file from an extension process.
    const prefs = await preferences.getPreferences(context, { name: TimetableFormAbility.IDS_PREFS_NAME });
    const raw = await prefs.get(TimetableFormAbility.IDS_KEY, '[]') as string;
    const ids = JSON.parse(raw) as string[];
    if (!Array.isArray(ids)) { throw new Error('卡片 ID 记录异常'); }
    const next = ids.filter((item: string): boolean => item !== id);
    if (!remove) { next.push(id); }
    await prefs.put(TimetableFormAbility.IDS_KEY, JSON.stringify(next));
    await prefs.flush();
  }

  private remember(id: string, remove: boolean): void {
    const task = TimetableFormAbility.queue.then((): Promise<void> => TimetableFormAbility.remember(this.context, id, remove));
    TimetableFormAbility.queue = task.catch((error: Error): void => {
      hilog.error(0x0000, 'YunshuForm', 'persist form ID failed: %{public}s', error.message);
    });
  }

  onAddForm(want: Want): formBindingData.FormBindingData {
    const value = want.parameters?.[formInfo.FormParam.IDENTITY_KEY];
    if (typeof value === 'string' && value.length > 0) { this.remember(value, false); }
    return formBindingData.createFormBindingData(TimetableFormAbility.readData(this.context));
  }

  onUpdateForm(formId: string): void {
    this.remember(formId, false);
    formProvider.updateForm(formId, formBindingData.createFormBindingData(TimetableFormAbility.readData(this.context)))
      .catch((error: BusinessError): void => {
        hilog.error(0x0000, 'YunshuForm', 'native form refresh failed code=%{public}d', error.code);
      });
  }

  onRemoveForm(formId: string): void { this.remember(formId, true); }

  onConfigurationUpdate(): void {
    TimetableFormAbility.refreshAll(this.context).catch((error: Error): void => {
      hilog.error(0x0000, 'YunshuForm', 'configuration refresh failed: %{public}s', error.message);
    });
  }

  // Call after AppStore.save has flushed. Supplying its snapshot avoids stale render payloads.
  static async refreshAll(context: common.Context, data?: AppData): Promise<void> {
    await TimetableFormAbility.queue;
    await preferences.removePreferencesFromCache(context, { name: TimetableFormAbility.IDS_PREFS_NAME });
    const prefs = await preferences.getPreferences(context, { name: TimetableFormAbility.IDS_PREFS_NAME });
    const raw = await prefs.get(TimetableFormAbility.IDS_KEY, '[]') as string;
    const ids = JSON.parse(raw) as string[];
    if (!Array.isArray(ids)) { throw new Error('卡片 ID 记录异常'); }
    const payload = data ? TimetableFormAbility.buildData(context, data) : TimetableFormAbility.readData(context);
    for (const id of ids) {
      try { await formProvider.updateForm(id, formBindingData.createFormBindingData(payload)); }
      catch (error) {
        const failure = error as BusinessError;
        if (failure.code === 16501001) {
          hilog.warn(0x0000, 'YunshuForm', 'stale form ID; removal callback will clean metadata');
        }
        else { throw new Error(`桌面卡片未刷新，请重新打开应用（${failure.code}）`); }
      }
    }
  }
}

export async function updateTimetableForms(context: common.Context, data: AppData): Promise<void> {
  await TimetableFormAbility.refreshAll(context, data);
}
