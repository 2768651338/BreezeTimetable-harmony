import { url } from '@kit.ArkTS';
import { AppEnvironment } from './AppEnvironment';

export class ShareCode {
  private static isValid(code: string): boolean {
    return /^(?:[A-Z0-9]{6}|[A-F0-9]{32})$/.test(code);
  }
  static normalize(input: string): string {
    const text = input.trim();
    const plain = text.replace(/\s/g, '').toUpperCase();
    if (ShareCode.isValid(plain)) { return plain; }
    const mention = /口令\s*[:：]\s*([A-Fa-f0-9]{32}|[A-Za-z0-9]{6})(?![A-Za-z0-9])/.exec(text);
    if (mention) { return mention[1].toUpperCase(); }
    if (text.length > 2000) { return text; }
    try {
      const target = new url.URL(text);
      if (!['http:', 'https:'].includes(target.protocol) || target.username || target.password) { return text; }
      let code = target.params.get('c') || target.params.get('shareCode') || '';
      if (!code && target.hash) {
        const route = new url.URL(target.hash.substring(1), target.origin);
        code = route.params.get('c') || route.params.get('shareCode') || '';
      }
      const normalized = code.trim().toUpperCase();
      return ShareCode.isValid(normalized) ? normalized : text;
    } catch (_) { return text; }
  }

  static validate(input: string): string {
    if (input.length > 2000) { throw new Error('分享内容过长，请只粘贴口令或分享链接'); }
    const code = ShareCode.normalize(input);
    if (!ShareCode.isValid(code)) { throw new Error('请输入 6 位或 32 位分享口令，也可粘贴完整分享文案或链接'); }
    return code;
  }

  static link(input: string): string {
    return `${AppEnvironment.API_BASE}timetable/importCode?shareCode=${encodeURIComponent(ShareCode.validate(input))}`;
  }

  static text(input: string, appName: string): string {
    const code = ShareCode.validate(input);
    return `我在${appName.trim() || '晚风课表'}分享了课程表，口令: ${code}。在晚风课表的口令导入中粘贴口令或链接：${ShareCode.link(code)}`;
  }
}
