import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { describe, it } from '@ohos/hypium';
import { LocalOnlyUi } from './LocalOnlyUi';
import { NativeSaveUi } from './NativeSaveUi';

export default function imageExportTest(): void {
  describe('YunshuImageExport', (): void => {
    it('render_encode_and_save_actual_week_png_through_native_documents', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi();
      await ui.launch(); await ui.tab(3);
      await ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH), 'actual PNG transfer page');
      await ui.tap(ON.text('导出完整课表图片', MatchPattern.STARTS_WITH), 'render and encode actual saved week');
      await NativeSaveUi.save(ui, '课表-第', '.png', '课表图片已导出');
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_IMAGE_FILE_VERIFIED ${ui.run}`);
    });
  });
}
