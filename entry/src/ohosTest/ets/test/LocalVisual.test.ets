import { abilityDelegatorRegistry, Component, ON, Rect } from '@kit.TestKit';
import { beforeAll, describe, it } from '@ohos/hypium';
import { LocalOnlyUi } from './LocalOnlyUi';

const APP_BUNDLE: string = 'com.yunshu.timetable';

class ClockStyleContract {
  style: string;
  renderId: string;
  timeId: string;
  spokenPrefix: string;

  constructor(style: string, renderId: string, timeId: string, spokenPrefix: string) {
    this.style = style;
    this.renderId = renderId;
    this.timeId = timeId;
    this.spokenPrefix = spokenPrefix;
  }
}

class ClockVisualEvidence {
  style: string = '';
  renderId: string = '';
  bounds: Rect | null = null;
  timeText: string = '';
  readStartedAt: number = 0;
  readFinishedAt: number = 0;
  path: string = '';
  captured: boolean = false;
}

class VisualClockActions {
  private ui: LocalOnlyUi;
  readonly styles: ClockStyleContract[] = [
    new ClockStyleContract('digital', 'clock-time', 'clock-time', '数字时钟，'),
    new ClockStyleContract('flip', 'clock-flip', 'clock-time-flip', '翻页卡片时钟，'),
    new ClockStyleContract('analog', 'clock-analog', 'clock-time-analog', '')
  ];

  constructor(ui: LocalOnlyUi) { this.ui = ui; }

  async clickId(id: string): Promise<void> {
    await this.ui.tap(ON.id(id).inWindow(APP_BUNDLE), `visual click ${id}`);
  }

  async visibleId(id: string): Promise<Component> {
    const component = await this.ui.seek(ON.id(id).inWindow(APP_BUNDLE), `visible ${id}`);
    const bounds = await component.getBounds();
    if (bounds.right <= bounds.left || bounds.bottom <= bounds.top) {
      throw new Error(`Visible ${id} has zero bounds: ${JSON.stringify(bounds)}`);
    }
    const appWindow = await this.ui.driver.findWindow({ bundleName: APP_BUNDLE });
    if (!appWindow) { throw new Error(`Application window missing while checking ${id}`); }
    const viewport = await appWindow.getBounds();
    if (Math.min(bounds.right, viewport.right) <= Math.max(bounds.left, viewport.left) ||
      Math.min(bounds.bottom, viewport.bottom) <= Math.max(bounds.top, viewport.top)) {
      throw new Error(`${id} does not intersect the visible application window`);
    }
    return component;
  }

  async week(): Promise<number> {
    const picker = await this.visibleId('page-title');
    const text = await picker.getText();
    const match = /^第(\d+)周/.exec(text);
    if (!match) { throw new Error(`Unexpected native week label: ${text}`); }
    const week = Number(match[1]);
    if (!Number.isInteger(week) || week < 1 || week > 52) {
      throw new Error(`Invalid displayed teaching week: ${text}`);
    }
    return week;
  }

  private async expectWeek(expected: number): Promise<void> {
    const actual = await this.week();
    if (actual !== expected) { throw new Error(`Week navigation: expected ${expected}, got ${actual}`); }
  }

  async weekRoundTrips(original: number): Promise<void> {
    await this.clickId('week-picker');
    const previous = await this.ui.seek(ON.id('previous-week').inWindow(APP_BUNDLE), 'previous-week availability');
    const canPrevious = await previous.isEnabled();
    const next = await this.ui.seek(ON.id('next-week').inWindow(APP_BUNDLE), 'next-week availability');
    const canNext = await next.isEnabled();
    if (!canPrevious && !canNext) {
      throw new Error('Visual precondition: no adjacent teaching week is enabled; navigation coverage cannot run');
    }
    if (canPrevious) {
      await this.clickId('previous-week');
      await this.ui.driver.pressBack(); await this.ui.dismissed(ON.id('week-picker-current'), 'close week selector');
      await this.ui.driver.waitForIdle(500, 5000);
      await this.expectWeek(original - 1);
      await this.clickId('week-picker');
      await this.clickId('next-week');
      await this.ui.driver.pressBack(); await this.ui.dismissed(ON.id('week-picker-current'), 'close week selector');
      await this.ui.driver.waitForIdle(500, 5000);
      await this.expectWeek(original);
    }
    if (canNext) {
      if (canPrevious) { await this.clickId('week-picker'); }
      await this.clickId('next-week');
      await this.ui.driver.pressBack(); await this.ui.dismissed(ON.id('week-picker-current'), 'close week selector');
      await this.ui.driver.waitForIdle(500, 5000);
      await this.expectWeek(original + 1);
      await this.clickId('week-picker');
      await this.clickId('previous-week');
      await this.ui.driver.pressBack(); await this.ui.dismissed(ON.id('week-picker-current'), 'close week selector');
      await this.ui.driver.waitForIdle(500, 5000);
      await this.expectWeek(original);
    }
  }

  async restoreWeek(original: number): Promise<void> {
    await this.ui.tab(0);
    if (await this.week() === original) {
      return;
    }
    if (!await this.ui.driver.findComponent(ON.id('week-picker-current'))) { await this.clickId('week-picker'); }
    await this.clickId(`week-choice-${original}`);
    await this.expectWeek(original);
  }

  async openClock(): Promise<void> {
    await this.ui.tab(2);
    await this.ui.required(ON.id('clock-panel').inWindow(APP_BUNDLE), 'clock panel through normal tab');
  }

  async renderedStyle(): Promise<ClockStyleContract> {
    let found: ClockStyleContract | null = null;
    for (const contract of this.styles) {
      const node = await this.ui.driver.findComponent(ON.id(contract.renderId).inWindow(APP_BUNDLE));
      if (node) {
        if (found) { throw new Error(`Multiple clock styles are rendered: ${found.style}, ${contract.style}`); }
        found = contract;
      }
    }
    if (!found) { throw new Error('No known native clock style is rendered'); }
    await this.visibleId(found.renderId);
    return found;
  }

  async selectStyle(contract: ClockStyleContract): Promise<void> {
    await this.ui.settingsEntry('tools', 'clock');
    await this.clickId(`settings-clock-style-${contract.style}`);
    await this.ui.saveSettings();
    await this.openClock();
  }

  private formattedTime(timestamp: number, seconds: boolean): string {
    const date = new Date(timestamp);
    const hours = date.getHours().toString().padStart(2, '0');
    const minutes = date.getMinutes().toString().padStart(2, '0');
    return `${hours}:${minutes}${seconds ? `:${date.getSeconds().toString().padStart(2, '0')}` : ''}`;
  }

  async inspectClock(contract: ClockStyleContract): Promise<ClockVisualEvidence> {
    const rendered = await this.renderedStyle();
    if (rendered.style !== contract.style) {
      throw new Error(`Clock style save: expected ${contract.style}, got ${rendered.style}`);
    }
    const evidence = new ClockVisualEvidence();
    evidence.style = contract.style;
    evidence.renderId = contract.renderId;
    const root = await this.visibleId(contract.renderId);
    evidence.bounds = await root.getBounds();
    const time = await this.visibleId(contract.timeId);
    evidence.readStartedAt = Date.now();
    const nativeText = await time.getText();
    evidence.readFinishedAt = Date.now();
    const display = contract.spokenPrefix && nativeText.startsWith(contract.spokenPrefix) ?
      nativeText.substring(contract.spokenPrefix.length) : nativeText;
    if (!/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/.test(display)) {
      throw new Error(`Invalid real clock text for ${contract.style}: ${nativeText}`);
    }
    // Compare with device-local Date across the actual read interval, allowing
    // two preceding one-second render ticks and a minute/day boundary.
    let currentTimeMatches = false;
    for (let stamp = evidence.readStartedAt - 2000; stamp <= evidence.readFinishedAt + 1000; stamp += 1000) {
      if (display === this.formattedTime(stamp, display.length === 8)) { currentTimeMatches = true; break; }
    }
    if (!currentTimeMatches) {
      throw new Error(`Clock ${contract.style} is not device current time: ${display}; read ${evidence.readStartedAt}..${evidence.readFinishedAt}`);
    }
    evidence.timeText = display;
    return evidence;
  }

  async capture(evidence: ClockVisualEvidence): Promise<void> {
    const delegator = abilityDelegatorRegistry.getAbilityDelegator();
    evidence.path = `${delegator.getAppContext().filesDir}/e2e-${this.ui.run}-visual-${evidence.style}-${Date.now()}.png`;
    evidence.captured = await this.ui.driver.screenCap(evidence.path);
    await delegator.print(`[E2E_VISUAL_SCREENSHOT] ${JSON.stringify(evidence)}`);
    if (!evidence.captured) { throw new Error(`Native screenshot failed for ${evidence.style}: ${evidence.path}`); }
  }

  async restoreStyle(original: ClockStyleContract): Promise<void> {
    // A failed save may leave this case's style draft open. Explicitly discard
    // that draft before selecting and saving the original rendered style.
    const dirty = await this.ui.driver.findComponent(ON.id('settings-dirty').inWindow(APP_BUNDLE));
    if (dirty) {
      await this.clickId('settings-discard');
      await this.clickId('settings-discard-confirm');
    }
    await this.ui.settingsEntry('tools', 'clock');
    await this.clickId(`settings-clock-style-${original.style}`);
    await this.ui.saveSettings();
    await this.openClock();
    await this.inspectClock(original);
  }
}

export default function localVisualTest(): void {
  describe('YunshuLocalOnlyVisual', (): void => {
    let ui: LocalOnlyUi;
    beforeAll(async (): Promise<void> => {
      ui = new LocalOnlyUi();
      await ui.launch();
    });

    it('week_navigation_and_three_clock_styles_restore_original', 0, async (): Promise<void> => {
      const actions = new VisualClockActions(ui);
      await ui.tab(0);
      const originalWeek = await actions.week();
      await actions.openClock();
      const originalStyle = await actions.renderedStyle();
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_VISUAL_ORIGINAL ${ui.run} style=${originalStyle.style} week=${originalWeek}`);
      let styleTouched = false;
      let failure: Error | null = null;
      try {
        await ui.tab(0);
        await actions.weekRoundTrips(originalWeek);
        for (const contract of actions.styles) {
          styleTouched = true;
          await actions.selectStyle(contract);
          const evidence = await actions.inspectClock(contract);
          await actions.capture(evidence);
        }
      } catch (error) { failure = error as Error; }
      try {
        if (styleTouched) { await actions.restoreStyle(originalStyle); }
        await actions.restoreWeek(originalWeek);
      } catch (error) {
        const restoration = error as Error;
        throw new Error(`${failure ? failure.message + '; ' : ''}Visual UI restoration failed: ${restoration.message}`);
      }
      if (failure) { throw failure; }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_VISUAL_VERIFIED ${ui.run}`);
    });
  });
}
