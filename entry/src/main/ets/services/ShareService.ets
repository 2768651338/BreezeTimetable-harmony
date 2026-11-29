import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { ShareCode } from './ShareCode';

export class ShareService {
  static async showCalendar(context: common.UIAbilityContext, uri: string, title: string): Promise<void> {
    const data = new systemShare.SharedData({ utd: uniformTypeDescriptor.UniformDataType.CALENDAR, uri: uri, title: title });
    const controller = new systemShare.ShareController(data);
    try { await controller.show(context, { selectionMode: systemShare.SelectionMode.SINGLE }); }
    catch (_) { throw new Error('日历分享面板未能打开，可保存 ICS 文件后从文件管理器分享'); }
  }

  static async show(context: common.UIAbilityContext, code: string, appName: string): Promise<void> {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
      content: ShareCode.text(code, appName), title: '分享课表'
    });
    const controller = new systemShare.ShareController(data);
    try { await controller.show(context, { selectionMode: systemShare.SelectionMode.SINGLE }); }
    catch (_) { throw new Error('系统分享面板未能打开，可复制分享文案后分享'); }
  }
}
