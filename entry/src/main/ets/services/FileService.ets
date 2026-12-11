import { common } from '@kit.AbilityKit';
import { picker, fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

export class FileService {
  static async exportJson(context: common.UIAbilityContext, text: string | (() => Promise<string>),
    name: string = '晚风课表', label: string = '课表备份'): Promise<boolean> {
    const view = new picker.DocumentViewPicker(context);
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = [`${name}-${Date.now()}.json`];
    options.fileSuffixChoices = [`${label}|.json`];
    const uris = await view.save(options);
    if (!uris.length) { return false; }
    const content = typeof text === 'string' ? text : await text();
    const file = await fileIo.open(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    try {
      const bytes = new util.TextEncoder().encodeInto(content);
      let offset = 0;
      while (offset < bytes.length) {
        const written = await fileIo.write(file.fd, bytes.buffer.slice(offset));
        if (written <= 0) { throw new Error('文件写入失败'); }
        offset += written;
      }
      await fileIo.fsync(file.fd);
      if ((await fileIo.stat(file.fd)).size !== bytes.length) { throw new Error('备份文件写入不完整，请重试导出'); }
    } finally { await fileIo.close(file); }
    return true;
  }

  static async importJson(context: common.UIAbilityContext): Promise<string | undefined> {
    const view = new picker.DocumentViewPicker(context);
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.fileSuffixFilters = ['.json'];
    const uris = await view.select(options);
    if (!uris.length) { return undefined; }
    const file = await fileIo.open(uris[0], fileIo.OpenMode.READ_ONLY);
    try {
      const stat = await fileIo.stat(file.fd);
      if (stat.size < 2 || stat.size > 4000000) { throw new Error('请选择小于 4 MB 的有效 JSON 备份'); }
      const buffer = new ArrayBuffer(stat.size);
      let offset = 0;
      while (offset < stat.size) {
        const chunk = new ArrayBuffer(stat.size - offset);
        const count = await fileIo.read(file.fd, chunk);
        if (count <= 0) { throw new Error('备份文件读取不完整'); }
        new Uint8Array(buffer).set(new Uint8Array(chunk, 0, count), offset);
        offset += count;
      }
      return util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(new Uint8Array(buffer));
    } finally { await fileIo.close(file); }
  }
}
