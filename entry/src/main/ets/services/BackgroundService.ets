import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { util, url } from '@kit.ArkTS';

/** 背景转换为有尺寸和体积限制的可移植图片，备份不依赖相册 URI 的临时授权。 */
export class BackgroundSelection {
  value: string = '';
  bytes: ArrayBuffer = new ArrayBuffer(0);
}

export class BackgroundService {
  static source(value: string): string {
    if (!value) { return ''; }
    if (['data:image/jpeg;base64,', 'data:image/png;base64,', 'data:image/webp;base64,'].some((prefix: string): boolean => value.startsWith(prefix))) { return value; }
    try {
      const location = new url.URL(value);
      if (location.protocol === 'https:' && !location.username && !location.password && location.hostname) { return value; }
    } catch (_) { /* 其他平台本地路径保留在备份中，不尝试访问本机文件。 */ }
    return '';
  }

  static async select(context: common.UIAbilityContext): Promise<BackgroundSelection | undefined> {
    const picker = new photoAccessHelper.PhotoViewPicker();
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const result = await picker.select(options);
    if (!result.photoUris.length) { return undefined; }
    const file = await fileIo.open(result.photoUris[0], fileIo.OpenMode.READ_ONLY);
    let source: image.ImageSource | undefined = undefined;
    try {
      const stat = await fileIo.stat(file.fd);
      if (stat.size <= 0 || stat.size > 25000000) { throw new Error('请选择不超过 25 MB 的图片'); }
      source = image.createImageSource(file.fd);
      const info = await source.getImageInfo();
      if (info.size.width <= 0 || info.size.height <= 0 || info.size.width * info.size.height > 100000000) { throw new Error('图片尺寸无效或超过一亿像素'); }
      const edges: number[] = [1400, 1024, 720];
      for (let attempt = 0; attempt < edges.length; attempt++) {
        const ratio = Math.min(1, edges[attempt] / Math.max(info.size.width, info.size.height));
        const size: image.Size = { width: Math.max(1, Math.round(info.size.width * ratio)), height: Math.max(1, Math.round(info.size.height * ratio)) };
        const decoding: image.DecodingOptions = { desiredSize: size, editable: false };
        const pixels = await source.createPixelMap(decoding);
        let packer: image.ImagePacker | undefined = undefined;
        try {
          packer = image.createImagePacker();
          const packing: image.PackingOption = { format: 'image/jpeg', quality: 80 - attempt * 8 };
          const bytes = await packer.packing(pixels, packing);
          if (bytes.byteLength > 0 && bytes.byteLength <= 450000) {
            const selected = new BackgroundSelection(); selected.bytes = bytes;
            selected.value = 'data:image/jpeg;base64,' + await new util.Base64Helper().encodeToString(new Uint8Array(bytes));
            return selected;
          }
        } finally {
          try { if (packer) { await packer.release(); } }
          finally { await pixels.release(); }
        }
      }
      throw new Error('图片压缩后仍超过课表背景限制，请选择内容更简洁的图片');
    } finally {
      try { if (source) { await source.release(); } }
      finally { await fileIo.close(file); }
    }
  }
}
