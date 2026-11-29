import { common } from '@kit.AbilityKit';
import { updateManager } from '@kit.AppGalleryKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

export class AppUpdateResult {
  state: string = 'idle';
  message: string = '通过华为应用市场检查鸿蒙版更新';
  code: number = 0;
}

/** Store results belong to this installed Harmony bundle, independently of Android release metadata. */
export class AppUpdateService {
  private static pending: Promise<AppUpdateResult> | undefined = undefined;
  private static automaticChecked: boolean = false;
  private static automaticPrompted: boolean = false;

  static claimAutomaticCheck(): boolean {
    if (AppUpdateService.automaticChecked) { return false; }
    AppUpdateService.automaticChecked = true; return true;
  }

  static claimAutomaticPrompt(): boolean {
    if (AppUpdateService.automaticPrompted) { return false; }
    AppUpdateService.automaticPrompted = true; return true;
  }

  private static failure(error: BusinessError): AppUpdateResult {
    const result = new AppUpdateResult(); result.state = 'error'; result.code = error.code || 0;
    let reason = '请稍后重试';
    if (error.code === 1009400001 || error.code === 1009400002) { reason = '请确认华为应用市场可用后重试'; }
    else if (error.code === 1009400003) { reason = '请检查网络后重试'; }
    else if (error.code === 1009400004) { reason = '请回到应用前台后重试'; }
    else if (error.code === 1009400005) { reason = '请先打开华为应用市场完成隐私协议确认，再回来重试'; }
    else if (error.code === 1009400006) { reason = '检查过于频繁，请稍后重试'; }
    result.message = `未能检查鸿蒙版更新，${reason}${result.code ? `（${result.code}）` : ''}`;
    return result;
  }

  private static async request(context: common.UIAbilityContext): Promise<AppUpdateResult> {
    try {
      const native = await updateManager.checkAppUpdate(context);
      hilog.info(0x0000, 'YunshuUpdate', 'actual AppGallery check result=%{public}d', native.updateAvailable);
      const result = new AppUpdateResult();
      if (native.updateAvailable === updateManager.UpdateAvailableCode.LATER_VERSION_EXIST) {
        result.state = 'available'; result.message = '发现鸿蒙新版本，可查看应用市场中的版本说明';
      } else if (native.updateAvailable === updateManager.UpdateAvailableCode.LATER_VERSION_NOT_EXIST) {
        result.state = 'current'; result.message = '华为应用市场未发现可更新的鸿蒙版本';
      } else { throw new Error('应用市场返回了无法识别的检查结果'); }
      return result;
    } catch (error) {
      hilog.error(0x0000, 'YunshuUpdate', 'actual AppGallery check failed code=%{public}s', String((error as BusinessError).code));
      return AppUpdateService.failure(error as BusinessError);
    }
  }

  static async check(context: common.UIAbilityContext): Promise<AppUpdateResult> {
    if (!AppUpdateService.pending) {
      const request = AppUpdateService.request(context);
      AppUpdateService.pending = request;
      request.then((): void => { if (AppUpdateService.pending === request) { AppUpdateService.pending = undefined; } });
    }
    const request = AppUpdateService.pending;
    // A timeout ends the visible wait, while retries still share any outstanding
    // native request. A delayed response cannot start a second request or dialog.
    return await new Promise<AppUpdateResult>((resolve): void => {
      const timer = setTimeout((): void => {
        const result = new AppUpdateResult(); result.state = 'unknown';
        result.message = '更新检查暂未完成，请稍后重试查看结果'; resolve(result);
      }, 25000);
      request.then((result: AppUpdateResult): void => { clearTimeout(timer); resolve(result); });
    });
  }

  static async show(context: common.UIAbilityContext): Promise<void> {
    try {
      const result = await updateManager.showUpdateDialog(context);
      if (result !== updateManager.ShowUpdateResultCode.SHOW_DIALOG_SUCCESS) { throw new Error('更新窗口未能打开，请重新检查更新'); }
    } catch (error) {
      const failure = error as BusinessError;
      throw new Error(failure.code ? AppUpdateService.failure(failure).message : failure.message || '更新窗口未能打开，请重试');
    }
  }
}
