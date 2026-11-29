import { abilityDelegatorRegistry, Component, Driver, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { process } from '@kit.ArkTS';
import { window } from '@kit.ArkUI';
import { inputMethod } from '@kit.IMEKit';
import { inputDevice } from '@kit.InputKit';
import { expect } from '@ohos/hypium';

class KeyboardDeviceDiagnostic {
  id: number = -1;
  name: string = '';
  sources: inputDevice.SourceType[] = [];
  keyboardType: number = 0;
  isVirtual: string = 'unreported';
  isLocal: string = 'unreported';
}

class InputProcessDiagnostic {
  runnerPid: number = 0;
  topBundle: string = '';
  topAbility: string = '';
  abilityProcess: string = '';
  sameProcessEntry: boolean = false;
  keyboards: KeyboardDeviceDiagnostic[] = [];
}

class InputDiagnostic {
  label: string = '';
  imeBundle: string = '';
  candidateFound: boolean = false;
  focusedCandidateFound: boolean = false;
  anyAppTextInputFocused: boolean = false;
  candidateFocused: boolean = false;
  appWindowFound: boolean = false;
  nativeInputReady: boolean = false;
  nativeInputError: string = '';
  hardwareKeyboardFound: boolean = false;
  keyboardMode: string = 'preparing';
  keyboardHeight: number = 0;
  fieldBounds: Rect | null = null;
  appWindowBounds: Rect | null = null;
  keyboardAvoidArea: window.AvoidArea | null = null;
  fieldText: string = '';
  stableForMs: number = 0;
}

class CaptureDiagnostic {
  label: string = '';
  path: string = '';
  captured: boolean = false;
  error: string = '';
}

export class LocalOnlyUi {
  readonly driver: Driver = Driver.create();
  readonly run: string;
  private captureFailures: boolean = true;
  private observeRecreatedInputs: boolean = false;
  private settingsCategory: string = '';
  private settingsSection: string = '';

  constructor(captureFailures: boolean = true, observeRecreatedInputs: boolean = false) {
    this.captureFailures = captureFailures;
    this.observeRecreatedInputs = observeRecreatedInputs;
    if (!this.driver) {
      throw new Error('Native UiTest Driver.create() returned null; inspect UiTestKit_exporter initialization in hilog');
    }
    const args = abilityDelegatorRegistry.getArguments();
    this.run = args.parameters['-s e2eRun'];
    if (!this.run || !/^[A-Za-z0-9-]{1,24}$/.test(this.run)) {
      throw new Error('Supply -s e2eRun with 1-24 ASCII letters, digits or hyphens; reuse it after restart');
    }
  }

  name(suffix: string): string {
    return `E2E-${this.run}-${suffix}`;
  }

  async launch(): Promise<void> {
    await abilityDelegatorRegistry.getAbilityDelegator().startAbility({
      bundleName: 'com.yunshu.timetable', moduleName: 'entry', abilityName: 'EntryAbility'
    });
    // startAbility resolves before the first accessible frame is necessarily
    // ready. Observe either home or a real subpage after cold initialization.
    if (!await this.driver.waitForComponent(ON.id('page-title'), 30000)) {
      await this.failureScreenshot('native application page did not appear after startAbility');
      throw new Error('Native application page did not appear after startAbility');
    }
    if (!await this.driver.findComponent(ON.id('week-picker'))) {
      await this.required(ON.id('header-back'), 'normal application navigation');
      await this.tab(0);
    }
  }

  async required(on: On, label: string): Promise<Component> {
    const component = await this.driver.waitForComponent(on, 15000);
    if (!component) {
      await this.failureScreenshot(`UI timeout: ${label}`);
      throw new Error(`UI timeout: ${label}`);
    }
    return component;
  }

  // Native in-process hierarchy access; no shell dumpLayout or device files.
  async search(on: On, label: string): Promise<Component | undefined> {
    const visible = await this.driver.findComponent(on);
    if (visible) { return visible; }
    const appearing = await this.driver.waitForComponent(on, 1200);
    if (appearing) { return appearing; }
    const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
    const nativeWindow = await window.getLastWindow(ability.context);
    if (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
      // A user dismisses the keyboard before scrolling controls it covers.
      // Never send a gesture through the keyboard or scroll its candidate list.
      await this.driver.pressBack();
      const deadline = Date.now() + 3000;
      while (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
        if (Date.now() >= deadline) { throw new Error(`Keyboard did not close before scrolling: ${label}`); }
        await this.driver.delayMs(100);
      }
      if (await this.driver.findComponent(ON.text('放弃本次编辑？'))) {
        throw new Error(`Back opened a discard dialog instead of only hiding the keyboard: ${label}`);
      }
    }
    // These application pages each have one native Scroll. Reacquire it after
    // every layout change, rather than holding references from all windows.
    for (let attempt = 0; attempt < 3; attempt++) {
      const current = await this.driver.findComponent(on);
      if (current) { return current; }
      let scroller = await this.driver.findComponent(ON.type('Scroll').scrollable(true).inWindow('com.yunshu.timetable'));
      if (!scroller) { return undefined; }
      try {
        await scroller.scrollToTop(4000);
        const atTop = await this.driver.findComponent(on);
        if (atTop) { return atTop; }
        scroller = await this.driver.findComponent(ON.type('Scroll').scrollable(true).inWindow('com.yunshu.timetable'));
        if (!scroller) { return undefined; }
        return await scroller.scrollSearch(on);
      }
      catch (error) {
        const detail = error as BusinessError;
        if (detail.code !== 17000004 || !detail.message.includes('NoCandidates') || attempt === 2) {
          await this.failureScreenshot(`native scroll failed: ${label}`);
          throw new Error(`Native Scroll failed for ${label} (${detail.code}): ${detail.message}`);
        }
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_UI] reacquire stale application Scroll: ${label}`);
        await this.driver.delayMs(150);
      }
    }
    return undefined;
  }

  async seek(on: On, label: string): Promise<Component> {
    const message = `[E2E_UI] seek: ${label}`;
    console.info(message);
    await abilityDelegatorRegistry.getAbilityDelegator().print(message);
    const component = await this.search(on, label);
    if (!component) {
      await this.failureScreenshot(`UI missing after native scrollSearch: ${label}`);
      throw new Error(`UI missing after native scrollSearch: ${label}`);
    }
    return component;
  }

  async tap(on: On, label: string): Promise<void> {
    let component = await this.seek(on, label);
    const deadline = Date.now() + 5000;
    let previous = '';
    let stableSince = Date.now();
    while (true) {
      component = await this.required(on, label);
      const bounds = JSON.stringify(await component.getBounds());
      if (bounds !== previous) { previous = bounds; stableSince = Date.now(); }
      if (Date.now() - stableSince >= 400) { break; }
      if (Date.now() >= deadline) { throw new Error(`Control did not stop moving before click: ${label}`); }
      await this.driver.delayMs(100);
    }
    expect(await component.isEnabled()).assertTrue();
    const clickBounds = await component.getBounds();
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_CLICK] ${label} bounds=${JSON.stringify(clickBounds)}`);
    await component.click();
  }

  private async failureScreenshot(label: string): Promise<void> {
    const delegator = abilityDelegatorRegistry.getAbilityDelegator();
    if (!this.captureFailures) {
      await delegator.print('[E2E_SCREENSHOT_SUPPRESSED] private credential surface');
      return;
    }
    const report = new CaptureDiagnostic();
    report.label = label;
    report.path = `${delegator.getAppContext().filesDir}/e2e-${this.run}-${Date.now()}.png`;
    try { report.captured = await this.driver.screenCap(report.path); }
    catch (error) {
      const detail = error as BusinessError;
      report.error = `${detail.code}: ${detail.message}`;
    }
    const message = `[E2E_SCREENSHOT] ${JSON.stringify(report)}`;
    console.info(message);
    await delegator.print(message);
  }

  private async physicalKeyboards(): Promise<KeyboardDeviceDiagnostic[]> {
    const keyboards: KeyboardDeviceDiagnostic[] = [];
    const ids = await inputDevice.getDeviceList();
    for (const id of ids) {
      const type = await inputDevice.getKeyboardType(id);
      if (type !== inputDevice.KeyboardType.ALPHABETIC_KEYBOARD) { continue; }
      const device = await inputDevice.getDeviceInfo(id);
      if (!device.sources.includes('keyboard') || device.isVirtual === true || device.isLocal === false) { continue; }
      const item = new KeyboardDeviceDiagnostic();
      item.id = id;
      item.name = device.name;
      item.sources = device.sources;
      item.keyboardType = type;
      item.isVirtual = device.isVirtual === undefined ? 'unreported' : device.isVirtual.toString();
      item.isLocal = device.isLocal === undefined ? 'unreported' : device.isLocal.toString();
      keyboards.push(item);
    }
    return keyboards;
  }

  private async focusedInput(on: On, label: string): Promise<Component> {
    const delegator = abilityDelegatorRegistry.getAbilityDelegator();
    // This API only returns an ability displayed in the caller's process.
    // Verify its identity before attributing any native IME state to the app.
    const ability = await delegator.getCurrentTopAbility();
    const identity = new InputProcessDiagnostic();
    identity.runnerPid = process.pid;
    identity.topBundle = ability.context.applicationInfo.name;
    identity.topAbility = ability.context.abilityInfo.name;
    identity.abilityProcess = ability.context.abilityInfo.process;
    identity.sameProcessEntry = identity.topBundle === 'com.yunshu.timetable' && identity.topAbility === 'EntryAbility';
    if (!identity.sameProcessEntry) {
      await delegator.print(`[E2E_INPUT_PROCESS] ${JSON.stringify(identity)}`);
      await this.failureScreenshot(`runner/process mismatch: ${label}`);
      throw new Error(`E2E environment mismatch: runner pid ${identity.runnerPid} has no same-process EntryAbility; native client state is not attributable to the product`);
    }
    const nativeWindow = await window.getLastWindow(ability.context);
    identity.keyboards = await this.physicalKeyboards();
    await delegator.print(`[E2E_INPUT_PROCESS] ${JSON.stringify(identity)}`);
    const hasHardwareKeyboard = identity.keyboards.length > 0;
    const appTarget = on.inWindow('com.yunshu.timetable');
    await this.seek(appTarget, label);
    if (!await this.driver.waitForIdle(500, 5000)) {
      await this.failureScreenshot(`page did not become idle before input: ${label}`);
      throw new Error(`Native page did not become idle before input: ${label}`);
    }
    const layoutDeadline = Date.now() + 5000;
    let layout = '';
    let layoutSince = 0;
    let clicked = false;
    while (Date.now() < layoutDeadline) {
      const target = await this.driver.findComponent(appTarget);
      if (target) {
        const bounds = await target.getBounds();
        const current = JSON.stringify(bounds);
        if (current !== layout) { layout = current; layoutSince = Date.now(); }
        else if (Date.now() - layoutSince >= 300) {
          await target.click();
          clicked = true;
          break;
        }
      }
      await this.driver.delayMs(100);
    }
    if (!clicked) { throw new Error(`Input field layout did not stabilize before click: ${label}`); }
    const imeBundle = inputMethod.getCurrentInputMethod().name;
    if (!imeBundle) { throw new Error(`No current native input method while focusing: ${label}`); }
    // ArkWeb's real IME attachment and viewport resize can consume most of the
    // native field budget on QA24. Keep every readiness assertion and the single
    // text injection, allowing the Web observer thirty seconds to settle.
    const deadline = Date.now() + (this.observeRecreatedInputs ? 30000 : 15000);
    let lastState = '';
    let lastDiagnostic = '';
    let stableSince = 0;
    let inputRequested = false;
    let nativeInputReady = false;
    let detachedRequests = 0;
    while (Date.now() < deadline) {
      // Re-query after focus/keyboard layout changes; never type while waiting.
      const candidate = await this.driver.findComponent(appTarget);
      const focused = await this.driver.findComponent(appTarget.focused(true));
      const appWindow = await this.driver.findWindow({ bundleName: 'com.yunshu.timetable' });
      const anyFocused = await this.driver.findComponent(ON.type('TextInput').inWindow('com.yunshu.timetable').focused(true));
      const keyboardArea = nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);
      const diagnostic = new InputDiagnostic();
      diagnostic.label = label;
      diagnostic.imeBundle = imeBundle;
      diagnostic.candidateFound = !!candidate;
      diagnostic.focusedCandidateFound = !!focused;
      diagnostic.anyAppTextInputFocused = !!anyFocused;
      diagnostic.appWindowFound = !!appWindow;
      diagnostic.nativeInputReady = nativeInputReady;
      diagnostic.hardwareKeyboardFound = hasHardwareKeyboard;
      diagnostic.keyboardAvoidArea = keyboardArea;
      diagnostic.keyboardHeight = keyboardArea.bottomRect.height;
      diagnostic.keyboardMode = diagnostic.keyboardHeight > 0 ? 'software' : hasHardwareKeyboard ? 'hardware' : 'preparing';
      const field = focused || candidate;
      if (field) {
        diagnostic.candidateFocused = await field.isFocused();
        diagnostic.fieldBounds = await field.getBounds();
        diagnostic.fieldText = `<${(await field.getText()).length} characters>`;
      }
      if (appWindow) { diagnostic.appWindowBounds = await appWindow.getBounds(); }
      diagnostic.stableForMs = stableSince > 0 ? Date.now() - stableSince : 0;
      const serialized = JSON.stringify(diagnostic);
      if (serialized !== lastDiagnostic) {
        lastDiagnostic = serialized;
        const message = `[E2E_INPUT] ${serialized}`;
        console.info(message);
        await abilityDelegatorRegistry.getAbilityDelegator().print(message);
      }
      if (focused && appWindow) {
        const fieldBounds = await focused.getBounds();
        const text = await focused.getText();
        const keyboardBounds = keyboardArea.bottomRect;
        const state = `${fieldBounds.left},${fieldBounds.top},${fieldBounds.right},${fieldBounds.bottom}|${keyboardBounds.left},${keyboardBounds.top},${keyboardBounds.width},${keyboardBounds.height}|${text}`;
        if (fieldBounds.right > fieldBounds.left && fieldBounds.bottom > fieldBounds.top) {
          if (state !== lastState) { lastState = state; stableSince = Date.now(); }
          else if (Date.now() - stableSince >= 600) {
            if (!inputRequested) {
              inputRequested = true;
              try {
                // A single public request checks the existing bound client.
                // It does not attach a replacement input listener or write text.
                await inputMethod.getController().showTextInput();
                nativeInputReady = true;
              } catch (error) {
                const detail = error as BusinessError;
                diagnostic.nativeInputError = `${detail.code}: ${detail.message}`;
                await delegator.print(`[E2E_INPUT] ${JSON.stringify(diagnostic)}`);
                if (detail.code === 12800009 && detachedRequests < 3) {
                  // A newly focused native editor can still be attaching its
                  // client. Observe attachment again within the same deadline;
                  // no text is injected, and no replacement client is attached.
                  if (detachedRequests === 0 && diagnostic.keyboardHeight === 0) {
                    const live = await this.driver.findComponent(appTarget);
                    if (live) {
                      await delegator.print(`[E2E_INPUT] refocus detached native editor once: ${label}`);
                      await live.click();
                    }
                  }
                  detachedRequests++;
                  inputRequested = false;
                  lastState = '';
                  stableSince = 0;
                  await this.driver.delayMs(300);
                  continue;
                }
                await this.failureScreenshot(`native input request failed: ${label}`);
                throw new Error(`Native input preparation failed for ${label}, same-process pid ${identity.runnerPid}: ${diagnostic.nativeInputError}`);
              }
              // Observe focus/text/layout stability again after the request.
              lastState = '';
              stableSince = 0;
            } else if (nativeInputReady && (diagnostic.keyboardHeight > 0 || hasHardwareKeyboard)) {
              console.info(`[E2E_UI] native client ready and focused input stable: ${label}, mode=${diagnostic.keyboardMode}`);
              return focused;
            }
          }
        } else { lastState = ''; stableSince = 0; }
      } else { lastState = ''; stableSince = 0; }
      await this.driver.delayMs(150);
    }
    await this.failureScreenshot(`input preparation timed out: ${label}`);
    throw new Error(`Input preparation timed out: ${label}; expected native client ready, stable focused app field, and observed software/hardware keyboard mode`);
  }

  private async preparedInput(on: On, label: string): Promise<Component> {
    for (let observation = 0; observation < 3; observation++) {
      try { return await this.focusedInput(on, label); }
      catch (error) {
        const detail = error as BusinessError;
        if (!this.observeRecreatedInputs || detail.code !== 17000004 ||
          !detail.message.includes('NoCandidates') || observation === 2) { throw error as Error; }
        // No text has been injected yet. Web focus/zoom can recreate AX nodes;
        // discard the stale reference and observe the genuine input again.
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_INPUT] observe recreated Web input before typing: ${label}`);
        if (!await this.driver.waitForIdle(500, 5000)) { throw new Error(`Web input did not settle before typing: ${label}`); }
      }
    }
    throw new Error(`Web input preparation did not complete: ${label}`);
  }

  async fill(on: On, value: string, label: string): Promise<void> {
    const component = await this.preparedInput(on, label);
    // Exactly one real injection/clear. No retry writes or partial expectations.
    if (value.length) { await component.inputText(value); }
    else { await component.clearText(); }
    const deadline = Date.now() + 3000;
    let actual = '';
    let found = false;
    do {
      const updated = await this.driver.findComponent(on.inWindow('com.yunshu.timetable'));
      found = !!updated;
      if (updated) {
        actual = await updated.getText();
        if (actual === value) { break; }
      }
      await this.driver.delayMs(100);
    } while (Date.now() < deadline);
    if (!found || actual !== value) { await this.failureScreenshot(`full-text assertion: ${label}`); }
    if (!found) { throw new Error(`Input field disappeared before full-text assertion: ${label}`); }
    expect(actual).assertEqual(value);
  }

  async fillSecret(on: On, value: string, label: string): Promise<void> {
    if (!value) { throw new Error(`Missing private test input: ${label}`); }
    const component = await this.preparedInput(on, label);
    await component.inputText(value);
    // Password controls may expose only mask characters. The real login result
    // verifies submission; never print or compare the credential in a report.
    if (!await this.driver.findComponent(on.inWindow('com.yunshu.timetable'))) {
      throw new Error(`Private input control disappeared: ${label}`);
    }
  }

  async value(on: On, expected: string, label: string): Promise<void> {
    const component = await this.seek(on, label);
    expect(await component.getText()).assertEqual(expected);
  }

  async valueContaining(on: On, expected: string, label: string): Promise<void> {
    const component = await this.seek(on, label);
    const deadline = Date.now() + 3000;
    let actual = await component.getText();
    while (!actual.includes(expected) && Date.now() < deadline) {
      await this.driver.delayMs(100);
      actual = await component.getText();
    }
    if (!actual.includes(expected)) {
      await this.failureScreenshot(`text does not contain expected value: ${label}`);
      throw new Error(`Text did not contain ${expected}: ${label}; actual=${actual}`);
    }
  }

  async dismissed(on: On, label: string): Promise<void> {
    const deadline = Date.now() + 5000;
    while (await this.driver.findComponent(on)) {
      if (Date.now() >= deadline) { throw new Error(`UI did not dismiss: ${label}`); }
      await this.driver.delayMs(100);
    }
  }

  async absent(on: On, label: string): Promise<void> {
    const component = await this.search(on, label);
    if (component) { throw new Error(`Unexpected UI record: ${label}`); }
  }

  async tab(index: number): Promise<void> {
    if (index < 0 || index > 3) { throw new Error(`Unknown destination: ${index}`); }
    if (!await this.driver.waitForIdle(500, 5000)) { throw new Error('Native page did not settle before navigation'); }
    if (await this.driver.findComponent(ON.id('week-picker-current'))) {
      await this.driver.pressBack();
      await this.dismissed(ON.id('week-picker-current'), 'week selector closed');
      await this.driver.waitForIdle(500, 5000);
    }
    // Follow the real back hierarchy, including settings subpages and the clock.
    for (let attempt = 0; attempt < 8; attempt++) {
      if (await this.driver.findComponent(ON.id('week-picker'))) { break; }
      const title = await (await this.required(ON.id('page-title'), 'current page before actual return')).getText();
      await this.required(ON.id('header-back'), `actual return control for destination ${index}`);
      await this.tap(ON.id('header-back'), 'return through actual header');
      const deadline = Date.now() + 10000;
      let changed = false;
      while (Date.now() < deadline) {
        if (await this.driver.findComponent(ON.text('放弃未保存的修改？'))) {
          throw new Error('Navigation requires an explicit decision for the real unsaved draft');
        }
        const nextTitle = await this.driver.findComponent(ON.id('page-title'));
        if (nextTitle && await nextTitle.getText() !== title) { changed = true; break; }
        await this.driver.delayMs(100);
      }
      if (!changed) { throw new Error(`Actual return did not change the page from ${title}`); }
      if (!await this.driver.waitForIdle(500, 5000)) { throw new Error('Native parent page did not settle after return'); }
    }
    await this.required(ON.id('week-picker'), 'actual timetable home');
    if (index === 0) { return; }
    if (index === 1) {
      await this.tap(ON.id('home-view-exam'), 'open home exam view');
      await this.tap(ON.id('home-manage-exams'), 'open actual exam manager');
      await this.seek(ON.id('exam-add'), 'actual exam manager');
      return;
    }
    await this.tap(ON.id('settings-open'), 'open settings menu');
    await this.required(ON.id('settings-category-tools'), 'actual settings menu');
    if (index === 2) {
      await this.tap(ON.id('settings-category-tools'), 'open reminders and tools');
      await this.tap(ON.text('课程时钟'), 'open actual course clock');
      await this.required(ON.id('clock-panel'), 'actual clock page');
    }
  }

  async settingsEntry(category: string, entry: string): Promise<void> {
    await this.tab(3);
    await this.tap(ON.id(`settings-category-${category}`), `settings category ${category}`);
    await this.tap(ON.id(`settings-entry-${entry}`), `settings entry ${entry}`);
    this.settingsCategory = category;
    this.settingsSection = entry;
  }

  async manualAddCourse(): Promise<void> {
    await this.tap(ON.id('add-course'), 'open course import and add menu');
    await this.tap(ON.id('manual-add-course'), 'open actual manual course form');
  }

  courseName(): On {
    return ON.id('course-input-name');
  }

  courseLocation(): On {
    return ON.id('course-input-location');
  }

  courseRemark(): On {
    return ON.id('course-input-remark');
  }

  courseCard(name: string): On {
    // Match the visible title or the button's combined accessibility text.
    // accessibilityText is not accessibilityDescription.
    return ON.text(name, MatchPattern.STARTS_WITH);
  }

  async saveCourse(): Promise<void> {
    await this.tap(ON.id('course-save'), 'save course');
    const collision = await this.driver.waitForComponent(ON.text('课程时间重叠'), 1000);
    if (collision) { await this.tap(ON.text('仍然保存'), 'confirm real timetable overlap'); }
    await this.required(ON.id('add-course'), 'course save acknowledged');
  }

  async createCourse(name: string): Promise<void> {
    await this.tab(0);
    await this.tap(ON.id('home-view-class'), 'open class view');
    await this.manualAddCourse();
    await this.fill(this.courseName(), name, 'course name');
    await this.tap(ON.type('Button').text('周日', MatchPattern.STARTS_WITH), 'Sunday');
    await this.tap(ON.type('Button').text('全选'), 'all teaching weeks');
    await this.saveCourse();
    await this.seek(this.courseCard(name), name);
  }

  async openCourse(name: string): Promise<void> {
    await this.tap(this.courseCard(name), name);
    const chooser = await this.driver.waitForComponent(ON.text('该时段共 ', MatchPattern.STARTS_WITH), 800);
    if (chooser) {
      await this.tap(ON.type('Button').text(name, MatchPattern.STARTS_WITH), 'choose exact E2E course');
    }
    await this.required(ON.id('course-detail-panel'), 'course details panel');
    await this.value(ON.id('course-detail-title'), name, 'course details opened exact course');
    await this.tap(ON.id('course-detail-edit'), 'edit from actual read-only course details');
    await this.required(ON.id('course-save'), 'course editor');
    await this.value(this.courseName(), name, 'opened exact course');
  }

  async deleteCourse(name: string): Promise<void> {
    await this.openCourse(name);
    await this.tap(ON.id('course-delete'), 'delete E2E course');
    await this.required(ON.text('删除课程？'), 'course delete confirmation');
    await this.tap(ON.text('删除'), 'confirm course deletion');
    await this.required(ON.id('add-course'), 'course deletion acknowledged');
    await this.absent(this.courseCard(name), 'deleted E2E course');
  }

  examDate(): string {
    const date = new Date();
    date.setDate(date.getDate() + 30);
    return `${date.getFullYear()}-${(date.getMonth() + 1).toString().padStart(2, '0')}-${date.getDate().toString().padStart(2, '0')}`;
  }

  async examField(field: string, value: string): Promise<void> {
    await this.fill(ON.id(`exam-input-${field}`), value, `exam ${field}`);
  }

  async saveExam(name: string): Promise<void> {
    await this.tap(ON.id('exam-save'), 'save exam');
    await this.seek(ON.id('exam-add').enabled(true), 'exam persistence acknowledged after normal scroll');
    await this.seek(ON.text(name), name);
  }

  async createExam(name: string): Promise<void> {
    await this.tab(1);
    await this.tap(ON.id('exam-add'), 'new local exam');
    await this.examField('name', name);
    await this.examField('date', this.examDate());
    await this.examField('start', '09:00');
    await this.examField('end', '10:00');
    await this.saveExam(name);
  }

  // API 12 has exact id matching. Discover the real generated record id from
  // its visible native card, then scope all actions to that id and name.
  async examId(name: string): Promise<string> {
    for (let attempt = 0; attempt < 3; attempt++) {
      await this.seek(ON.text(name), name);
      const cards = await this.driver.findComponents(
        ON.id('exam-card-', MatchPattern.STARTS_WITH).type('Column').inWindow('com.yunshu.timetable'));
      if (cards && cards.length > 0) {
        for (const card of cards) {
          let id = '';
          try {
            id = await card.getId();
          } catch (error) {
            const detail = error as BusinessError;
            if (detail.code === 17000004 && detail.message.includes('NoCandidates')) { break; }
            throw error as Error;
          }
          if (id.startsWith('exam-card-')) {
            const title = await this.driver.findComponent(ON.text(name).within(ON.id(id)));
            if (title) { return id.substring('exam-card-'.length); }
          }
        }
      }
      await this.driver.delayMs(150);
    }
    throw new Error(`Cannot resolve a live native exam card id for ${name}`);
  }

  async examAction(name: string, action: string): Promise<void> {
    const id = await this.examId(name);
    await this.tap(ON.id(`exam-${action}-${id}`), `${action} ${name}`);
  }

  async deleteExam(name: string): Promise<void> {
    await this.examAction(name, 'delete');
    await this.tap(ON.id('exam-delete-confirm'), 'confirm E2E exam deletion');
    const deadline = Date.now() + 30000;
    while (await this.driver.findComponent(ON.id('exam-delete-confirm')) ||
      await this.driver.findComponent(ON.type('Progress').inWindow('com.yunshu.timetable'))) {
      if (Date.now() >= deadline) { throw new Error('Exam deletion not acknowledged'); }
      await this.driver.delayMs(150);
    }
    await this.dismissed(ON.text(name), 'deleted exam after persistence acknowledgement');
    await this.absent(ON.text(name), 'deleted E2E exam');
  }

  async addTemplate(name: string): Promise<void> {
    await this.tap(ON.id('settings-template-add'), 'add inactive schedule template');
    await this.fill(ON.id('settings-template-name'), name, 'E2E template name');
  }

  async saveSettings(): Promise<void> {
    // Save is the last control in the settings Scroll. Use the real native
    // bottom gesture instead of scanning the complete long form from its top.
    const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
    const nativeWindow = await window.getLastWindow(ability.context);
    if (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
      await this.driver.pressBack();
      const deadline = Date.now() + 3000;
      while (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
        if (Date.now() >= deadline) { throw new Error('Keyboard did not close before settings save'); }
        await this.driver.delayMs(100);
      }
    }
    // Short category pages already expose Save. seek() scrolls the actual
    // settings page only when the target is outside the visible viewport.
    await this.tap(ON.id('settings-save'), 'save settings');
    await this.required(ON.id('status-message').text('设置已保存'), 'settings persistence acknowledged');
    await this.dismissed(ON.id('settings-dirty'), 'saved settings draft is clean before navigation');
    if (!this.settingsCategory || !this.settingsSection) {
      throw new Error('Settings were not opened through a known category and entry');
    }
    await this.settingsEntry(this.settingsCategory, this.settingsSection);
  }

  async deleteTemplate(name: string): Promise<void> {
    await this.tap(ON.type('Button').text(name), 'select exact E2E template');
    await this.value(ON.id('settings-template-name'), name, 'selected E2E template');
    await this.tap(ON.id('settings-template-delete'), 'delete E2E template');
    await this.tap(ON.id('settings-template-delete-confirm'), 'confirm E2E template deletion');
    await this.saveSettings();
    await this.absent(ON.type('Button').text(name), 'deleted E2E template');
  }
}
