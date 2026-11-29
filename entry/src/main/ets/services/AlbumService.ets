import { common } from '@kit.AbilityKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { url, util } from '@kit.ArkTS';

export class AlbumPhoto {
  uri: string = '';
  title: string = '';
}

export class AlbumService {
  static async savePng(context: common.UIAbilityContext, bytes: ArrayBuffer, week: number): Promise<AlbumPhoto | undefined> {
    if (!bytes.byteLength || !Number.isInteger(week) || week < 1 || week > 52) { throw new Error('待保存的课表图片无效'); }
    const title = `课表-第${week}周-${Date.now()}`;
    const path = `${context.cacheDir}/timetable-${util.generateRandomUUID()}.png`;
    const source = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    let helper: photoAccessHelper.PhotoAccessHelper | undefined = undefined;
    let created = false;
    try {
      let offset = 0;
      while (offset < bytes.byteLength) {
        const count = await fileIo.write(source.fd, bytes.slice(offset));
        if (count <= 0) { throw new Error('课表图片缓存未完整写入'); }
        offset += count;
      }
      await fileIo.fsync(source.fd);
      helper = photoAccessHelper.getPhotoAccessHelper(context);
      const config: photoAccessHelper.PhotoCreationConfig = {
        title: title, fileNameExtension: 'png', photoType: photoAccessHelper.PhotoType.IMAGE,
        subtype: photoAccessHelper.PhotoSubtype.DEFAULT
      };
      const uris = await helper.showAssetsCreationDialog([fileUri.getUriFromPath(path)], [config]);
      if (!uris.length) { return undefined; }
      created = true;
      if (uris.length !== 1) { throw new Error('系统返回的相册图片数量异常'); }
      const address = new url.URL(uris[0]);
      if (address.protocol !== 'file:' || address.hostname !== 'media') { throw new Error('系统返回的相册位置无效'); }
      const destination = await fileIo.open(uris[0], fileIo.OpenMode.WRITE_ONLY);
      try {
        await fileIo.copyFile(source.fd, destination.fd);
        await fileIo.fsync(destination.fd);
        if ((await fileIo.stat(destination.fd)).size !== bytes.byteLength) { throw new Error('相册图片未完整写入'); }
      } finally { await fileIo.close(destination); }
      const result = new AlbumPhoto(); result.uri = uris[0]; result.title = title;
      return result;
    } catch (error) {
      const detail = (error as Error).message || '请检查剩余存储空间后重试';
      throw new Error(created ? `相册已创建「${title}」，但图片写入未确认。请先在相册检查该图片再决定是否重新保存。${detail}` : `课表图片未保存到相册：${detail}`);
    } finally {
      try { await fileIo.close(source); }
      finally {
        try { if (helper) { await helper.release(); } }
        finally {
          try { await fileIo.unlink(path); }
          catch (error) { hilog.warn(0x0000, 'YunshuImage', 'Own export cache cleanup failed: %{public}s', (error as Error).message); }
        }
      }
    }
  }
}
