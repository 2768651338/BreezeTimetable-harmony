import { common } from '@kit.AbilityKit';
import { picker, fileIo, fileUri } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { CalendarPlan } from './CalendarPlan';
import { writeCalendar } from './IcsBridge';
import { ShareService } from './ShareService';

export class IcsFileService {
  private static bytes(plan: CalendarPlan): Uint8Array {
    if (!plan.occurrences.length) { throw new Error('所选范围没有今天及以后的课程，未创建空日历文件'); }
    const bytes = new util.TextEncoder().encodeInto(writeCalendar(plan.records(), Date.now()));
    if (!bytes.length || bytes.length > 4000000) { throw new Error('日历文件超过 4 MB，本次未保存；请选择单周范围'); }
    return bytes;
  }

  private static async write(path: string, bytes: Uint8Array): Promise<void> {
    const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const written = await fileIo.write(file.fd, bytes.buffer.slice(offset));
        if (written <= 0) { throw new Error('ICS 日历文件未完整写入，请重新保存'); }
        offset += written;
      }
      await fileIo.fsync(file.fd);
      if ((await fileIo.stat(file.fd)).size !== bytes.length) { throw new Error('ICS 日历文件长度异常，请重新保存'); }
    } finally { await fileIo.close(file); }
  }

  static async share(context: common.UIAbilityContext, plan: CalendarPlan): Promise<void> {
    const bytes = IcsFileService.bytes(plan); const now = Date.now(); let retained = 0;
    for (const name of await fileIo.listFile(context.cacheDir)) {
      const own = /^yunshu-calendar-(\d{13})-[A-Za-z0-9-]+\.ics$/.exec(name);
      if (!own) { continue; }
      if (Number(own[1]) < now - 86400000) { await fileIo.unlink(`${context.cacheDir}/${name}`); }
      else { retained++; }
    }
    if (retained >= 32) { throw new Error('分享临时空间不足，请保存 ICS 文件后从文件管理器分享'); }
    const path = `${context.cacheDir}/yunshu-calendar-${now}-${util.generateRandomUUID()}.ics`;
    await IcsFileService.write(path, bytes);
    // Retain the exact source for 24 hours: closing the panel can precede a
    // receiving application's read. Opening a panel never means delivery.
    await ShareService.showCalendar(context, fileUri.getUriFromPath(path), `课程日历 · ${plan.label} · ${plan.occurrences.length} 条`);
  }

  static async export(context: common.UIAbilityContext, plan: CalendarPlan): Promise<boolean> {
    const bytes = IcsFileService.bytes(plan);
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = [`晚风课表-${plan.week ? '第' + plan.week + '周' : '整个学期'}-${Date.now()}.ics`];
    options.fileSuffixChoices = ['iCalendar 日历|.ics'];
    const uris = await new picker.DocumentViewPicker(context).save(options);
    if (!uris.length) { return false; }
    await IcsFileService.write(uris[0], bytes);
    return true;
  }
}
