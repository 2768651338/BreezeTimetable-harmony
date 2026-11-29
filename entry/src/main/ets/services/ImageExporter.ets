import { common } from '@kit.AbilityKit';
import { picker, fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { i18n } from '@kit.LocalizationKit';
import { LengthMetricsUnit } from '@kit.ArkUI';
import { AppData, Course, ScheduleTemplate, SectionTime, weekDates, dateText } from '../model/Models';
import { SnapshotCodec, SnapshotJson } from './SnapshotCodec';
import { AlbumService, AlbumPhoto } from './AlbumService';

class ExportCourse {
  number: number = 0;
  course: Course = new Course();
  conflicts: number[] = [];
  lines: string[] = [];
}

/** Full-week raster export, independent of the visible UI, scroll position and WebView. */
export class ImageExporter {
  private static readonly WIDTH: number = 1920;
  private static readonly PADDING: number = 48;
  private static readonly LABEL: number = 126;
  private static readonly TOP: number = 204;
  private static readonly ROW: number = 108;
  private static readonly LINE: number = 32;
  // Canvas and PixelMap both hold raster memory. Refuse oversized output as a
  // complete operation instead of cropping sections, courses or the appendix.
  private static readonly MAX_PIXELS: number = 16000000;
  private static readonly MAX_HEIGHT: number = 16000;
  private static exporting: boolean = false;

  static async export(context: common.UIAbilityContext, data: AppData, week: number,
    appName: string = '晚风课表'): Promise<boolean> {
    if (ImageExporter.exporting) { throw new Error('课表图片正在导出，请等待本次操作完成'); }
    ImageExporter.exporting = true;
    try {
      const bytes = await ImageExporter.render(data, week, appName);
      return await ImageExporter.saveDocument(context, bytes, week);
    } finally {
      ImageExporter.exporting = false;
    }
  }

  static async saveToAlbum(context: common.UIAbilityContext, data: AppData, week: number,
    appName: string = '晚风课表'): Promise<AlbumPhoto | undefined> {
    if (ImageExporter.exporting) { throw new Error('课表图片正在导出，请等待本次操作完成'); }
    ImageExporter.exporting = true;
    try { return await AlbumService.savePng(context, await ImageExporter.render(data, week, appName), week); }
    finally { ImageExporter.exporting = false; }
  }

  private static async saveDocument(context: common.UIAbilityContext, bytes: ArrayBuffer, week: number): Promise<boolean> {
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = [`课表-第${week}周-${Date.now()}.png`];
    options.fileSuffixChoices = ['PNG 课表图片|.png'];
    const view = new picker.DocumentViewPicker(context);
    const uris = await view.save(options);
    if (!uris.length) { return false; }
    const file = await fileIo.open(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.byteLength) {
        const written = await fileIo.write(file.fd, bytes.slice(offset));
        if (written <= 0) { throw new Error('PNG 图片未完整写入，请重试导出'); }
        offset += written;
      }
      await fileIo.fsync(file.fd);
      if ((await fileIo.stat(file.fd)).size !== bytes.byteLength) { throw new Error('保存的图片长度异常，请重新导出'); }
    } finally { await fileIo.close(file); }
    return true;
  }

  private static async render(source: AppData, week: number, appName: string): Promise<ArrayBuffer> {
    const data = SnapshotCodec.decode(JSON.stringify(source));
    SnapshotJson.integer(week, '导出周次', 1, data.settings.maxWeek);
    if (!appName.trim() || appName.length > 200 || /[\x00-\x1f\x7f]/.test(appName)) {
      throw new Error('导出标题无效');
    }
    const template = data.templates.find((t: ScheduleTemplate): boolean => t.id === data.settings.activeScheduleId);
    if (!template || !template.times.length) { throw new Error('请先设置完整的课程作息'); }
    const days = data.settings.weekStartsOnSunday ? ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'] :
      ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
    const minimumHeight = ImageExporter.TOP + template.times.length * ImageExporter.ROW + 224 +
      data.courses.filter((course: Course): boolean => course.weeks.includes(week)).length * (ImageExporter.LINE * 4 + 36);
    if (minimumHeight > ImageExporter.MAX_HEIGHT || minimumHeight * ImageExporter.WIDTH > ImageExporter.MAX_PIXELS) {
      throw new Error('完整课表及课程明细超过图片尺寸上限，本次未生成截断图片');
    }
    const entries = ImageExporter.entries(data, week);
    // Use a tiny native canvas to measure the appendix before allocating a full raster.
    const measureCanvas = new OffscreenCanvas(1, 1, LengthMetricsUnit.PX);
    let height: number = 0;
    try {
      const measure = measureCanvas.getContext('2d', new RenderingContextSettings(true));
      measure.font = `${data.settings.themeMode === 'dark' ? 360 : 400} 24px sans-serif`;
      entries.forEach((entry: ExportCourse): void => {
        const course = entry.course;
        const paragraphs: string[] = [
          `#${entry.number}  ${course.name}`,
          `${days[course.dayIndex]} · 第 ${course.startSection}–${course.endSection} 节 · 第 ${week} 周`,
          `地点：${course.location || '未填写'}    教师：${course.teacher || '未填写'}`,
          `备注：${course.remark || '未填写'}`
        ];
        if (entry.conflicts.length) { paragraphs.push(`重叠课程：${entry.conflicts.map((n: number): string => `#${n}`).join('、')}`); }
        paragraphs.forEach((paragraph: string): void => {
          entry.lines.push(...ImageExporter.wrap(measure, paragraph, ImageExporter.WIDTH - ImageExporter.PADDING * 2 - 40));
        });
      });
      const appendixHeight = entries.reduce((sum: number, entry: ExportCourse): number =>
        sum + entry.lines.length * ImageExporter.LINE + 36, 0);
      height = ImageExporter.TOP + template.times.length * ImageExporter.ROW + 144 + appendixHeight + 80;
      if (height > ImageExporter.MAX_HEIGHT || height * ImageExporter.WIDTH > ImageExporter.MAX_PIXELS) {
        throw new Error('完整课表及课程明细超过图片尺寸上限，请先减少单周课程信息；本次未生成截断图片');
      }
    } finally {
      measureCanvas.width = 0;
      measureCanvas.height = 0;
    }

    const canvas = new OffscreenCanvas(ImageExporter.WIDTH, height, LengthMetricsUnit.PX);
    let pixelMap: image.PixelMap | undefined = undefined;
    let packer: image.ImagePacker | undefined = undefined;
    try {
      const paint = canvas.getContext('2d', new RenderingContextSettings(true));
      ImageExporter.draw(paint, data, template, entries, days, week, appName, height);
      pixelMap = paint.getPixelMap(0, 0, ImageExporter.WIDTH, height);
      // Encode before starting the picker; allocation/encoding failures must not
      // leave the user with an empty document and a misleading success result.
      packer = image.createImagePacker();
      const packing: image.PackingOption = { format: 'image/png', quality: 100 };
      const bytes = await packer.packing(pixelMap, packing);
      if (!bytes.byteLength) { throw new Error('系统未生成有效 PNG 图片'); }
      // Keep only the encoded PNG while the user interacts with the document picker.
      const completedPacker = packer;
      packer = undefined;
      await completedPacker.release();
      const completedMap = pixelMap;
      pixelMap = undefined;
      await completedMap.release();
      canvas.width = 0;
      canvas.height = 0;
      return bytes;
    } catch (error) {
      if (error instanceof Error) { throw error; }
      throw new Error('图片生成或保存失败，请检查剩余存储空间后重试');
    } finally {
      try {
        if (packer) { await packer.release(); }
      } finally {
        try {
          if (pixelMap) { await pixelMap.release(); }
        } finally {
          canvas.width = 0;
          canvas.height = 0;
        }
      }
    }
  }

  private static entries(data: AppData, week: number): ExportCourse[] {
    const courses = data.courses.filter((course: Course): boolean => course.weeks.includes(week))
      .sort((a: Course, b: Course): number => a.dayIndex - b.dayIndex || a.startSection - b.startSection || a.endSection - b.endSection || a.id - b.id);
    const entries = courses.map((course: Course, index: number): ExportCourse => {
      const entry = new ExportCourse();
      entry.number = index + 1; entry.course = course;
      return entry;
    });
    entries.forEach((entry: ExportCourse): void => {
      entry.conflicts = entries.filter((other: ExportCourse): boolean => other.number !== entry.number &&
        other.course.dayIndex === entry.course.dayIndex && other.course.startSection <= entry.course.endSection &&
        other.course.endSection >= entry.course.startSection).map((other: ExportCourse): number => other.number);
    });
    return entries;
  }

  /** Native ICU line boundaries preserve combining characters and joined Emoji.
   * An indivisible token wider than the line stays whole and fillText scales it. */
  private static wrap(paint: OffscreenCanvasRenderingContext2D, text: string, maxWidth: number): string[] {
    const result: string[] = [];
    text.split(/\r\n|\r|\n/).forEach((paragraph: string): void => {
      const iterator = i18n.getLineInstance('zh-CN');
      iterator.setLineBreakText(paragraph);
      let start = iterator.first();
      let end = iterator.next();
      let line = '';
      while (end !== -1) {
        const token = paragraph.substring(start, end);
        if (line && paint.measureText(line + token).width > maxWidth) { result.push(line); line = ''; }
        line += token;
        start = end;
        end = iterator.next();
      }
      if (start < paragraph.length) { line += paragraph.substring(start); }
      result.push(line);
    });
    return result;
  }

  private static draw(paint: OffscreenCanvasRenderingContext2D, data: AppData, template: ScheduleTemplate,
    entries: ExportCourse[], days: string[], week: number, appName: string, height: number): void {
    const dark = data.settings.themeMode === 'dark';
    const ink = dark ? '#ECEBF2' : '#353440';
    const muted = dark ? '#B8B6C6' : '#6E6B7D';
    const surface = dark ? '#24252E' : '#EEEFF4';
    const occupied = dark ? '#343144' : '#E1DEF3';
    const weight = dark ? 360 : 400;
    const width = ImageExporter.WIDTH;
    const pad = ImageExporter.PADDING;
    const cellWidth = (width - pad * 2 - ImageExporter.LABEL) / 7;
    paint.fillStyle = dark ? '#1B1C24' : '#F7F8FC';
    paint.fillRect(0, 0, width, height);
    paint.textBaseline = 'top';
    paint.textAlign = 'left';
    paint.fillStyle = ink;
    paint.font = `${dark ? 560 : 600} 46px sans-serif`;
    paint.fillText(appName, pad, 42, width - pad * 2);
    paint.font = `${weight} 26px sans-serif`;
    paint.fillStyle = muted;
    paint.fillText(`第 ${week} 周 / 共 ${data.settings.maxWeek} 周 · ${template.name} · ${entries.length} 门课程`, pad, 110, width - pad * 2);
    const dates = data.settings.startDate ? weekDates(data.settings, week) : [];
    paint.font = `${weight} 25px sans-serif`;
    paint.fillText('节次 / 时间', pad, 158, ImageExporter.LABEL - 10);
    for (let day = 0; day < 7; day++) {
      const label = dates.length ? `${days[day]}  ${dates[day].getMonth() + 1}/${dates[day].getDate()}` : days[day];
      paint.fillText(label, pad + ImageExporter.LABEL + day * cellWidth + 12, 158, cellWidth - 24);
    }
    template.times.forEach((time: SectionTime, index: number): void => {
      const y = ImageExporter.TOP + index * ImageExporter.ROW;
      paint.fillStyle = ink;
      paint.font = `${dark ? 460 : 500} 25px monospace`;
      paint.fillText(`第${time.index}节`, pad, y + 16, ImageExporter.LABEL - 12);
      paint.font = `${weight} 21px monospace`;
      paint.fillStyle = muted;
      paint.fillText(time.start, pad, y + 51, ImageExporter.LABEL - 12);
      paint.fillText(time.end, pad, y + 77, ImageExporter.LABEL - 12);
      for (let day = 0; day < 7; day++) {
        const x = pad + ImageExporter.LABEL + day * cellWidth;
        const matching = entries.filter((entry: ExportCourse): boolean => entry.course.dayIndex === day &&
          entry.course.startSection <= time.index && entry.course.endSection >= time.index);
        paint.fillStyle = matching.length ? occupied : surface;
        paint.fillRect(x + 2, y + 2, cellWidth - 4, ImageExporter.ROW - 4);
        paint.fillStyle = matching.length ? ink : muted;
        paint.font = `${weight} 22px sans-serif`;
        if (!matching.length) { paint.fillText('—', x + 12, y + 40, cellWidth - 24); }
        matching.slice(0, 2).forEach((entry: ExportCourse, position: number): void => {
          paint.fillText(`#${entry.number} ${entry.course.name}`, x + 12, y + 12 + position * 29, cellWidth - 24);
        });
        if (matching.length > 1) {
          paint.fillStyle = dark ? '#D5C7FB' : '#62508E';
          paint.font = `${weight} 20px sans-serif`;
          paint.fillText(`${matching.length} 门重叠 · 详见下方明细`, x + 12, y + 77, cellWidth - 24);
        }
      }
    });
    let y = ImageExporter.TOP + template.times.length * ImageExporter.ROW + 34;
    paint.fillStyle = ink;
    paint.font = `${dark ? 510 : 550} 30px sans-serif`;
    paint.fillText('本周课程明细与重叠列表', pad, y, width - pad * 2);
    y += 48;
    paint.font = `${weight} 22px sans-serif`;
    paint.fillStyle = muted;
    paint.fillText('所有课程均在下方逐条列出；编号对应上方网格，长文本完整换行保留。', pad, y, width - pad * 2);
    y += 54;
    if (!entries.length) {
      paint.fillText('本周没有课程，以上包含全部作息节次。', pad, y, width - pad * 2);
    }
    paint.font = `${weight} 24px sans-serif`;
    entries.forEach((entry: ExportCourse): void => {
      paint.fillStyle = surface;
      paint.fillRect(pad, y - 10, width - pad * 2, entry.lines.length * ImageExporter.LINE + 16);
      paint.fillStyle = ink;
      entry.lines.forEach((line: string): void => {
        paint.fillText(line, pad + 20, y, width - pad * 2 - 40);
        y += ImageExporter.LINE;
      });
      y += 36;
    });
    paint.fillStyle = muted;
    paint.font = `${weight} 20px sans-serif`;
    paint.fillText(`生成于 ${dateText(new Date())} · 完整一周课表 · ${appName}`, pad, height - 46, width - pad * 2);
  }
}
