import { accessibility } from '@kit.AccessibilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';

/**
 * 系统「减少动态效果」偏好的读取与订阅。
 *
 * 该接口自 API 23 起提供，而本应用 compatibleSdkVersion 为 12，
 * 因此在低版本设备上必须静默降级为「不减少动态」，不能抛异常也不能假设接口存在。
 */
export class MotionPrefs {
  /** 当前设备是否支持无障碍「减少动态效果」查询。 */
  static supported(): boolean {
    try {
      return deviceInfo.sdkApiVersion >= 23;
    } catch (error) {
      return false;
    }
  }

  /** 同步读取一次偏好；不支持或读取失败时返回 false（保持动画）。 */
  static reduceMotion(): boolean {
    if (!MotionPrefs.supported()) { return false; }
    try {
      return accessibility.isAnimationReduceEnabledSync();
    } catch (error) {
      return false;
    }
  }

  /**
   * 订阅偏好变化；返回取消订阅函数。
   * 回调只应在偏好真正改变时触发一次轻量状态更新。
   */
  static observe(onChange: (reduce: boolean) => void): () => void {
    if (!MotionPrefs.supported()) { return (): void => {}; }
    try {
      const callback = (enabled: boolean): void => { onChange(enabled); };
      accessibility.onAnimationReduceStateChange(callback);
      return (): void => {
        try {
          accessibility.offAnimationReduceStateChange(callback);
        } catch (error) {
          // 取消订阅失败不影响界面，忽略。
        }
      };
    } catch (error) {
      return (): void => {};
    }
  }
}
