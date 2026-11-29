import { UIAbility, Configuration, ConfigurationConstant, Want, AbilityConstant } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  private receiveWidget(want: Want): void {
    const source = want.parameters?.['source'];
    if (source === 'timetable_card' || source === 'timetable_small_card') {
      AppStorage.setOrCreate('widgetOpenRequested', true);
    }
  }

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void { this.receiveWidget(want); }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void { this.receiveWidget(want); }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index').catch((err: Error): void => { console.error('晚风课表页面加载失败：' + err.message); });
  }

  onConfigurationUpdate(config: Configuration): void {
    AppStorage.setOrCreate('systemDark', config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }
}
