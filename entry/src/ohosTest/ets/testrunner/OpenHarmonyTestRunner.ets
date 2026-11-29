import { abilityDelegatorRegistry, TestRunner } from '@kit.TestKit';
import { Hypium } from '@ohos/hypium';

// The SDK's standard Stage runner entry. Hypium owns execution and reporting.
export default class OpenHarmonyTestRunner implements TestRunner {
  onPrepare(): void {
    console.info('Yunshu localOnly UiTest: prepare');
  }

  async onRun(): Promise<void> {
    const delegator = abilityDelegatorRegistry.getAbilityDelegator();
    if (!delegator) { throw new Error('Native AbilityDelegator is unavailable in TestRunner.onRun'); }
    // UiTest's native exporter connects when its module is evaluated. Import
    // the suite only after the runtime has registered the test delegator.
    const tests = await import('../test/List.test');
    Hypium.hypiumTest(delegator, abilityDelegatorRegistry.getArguments(), tests.default);
  }
}
