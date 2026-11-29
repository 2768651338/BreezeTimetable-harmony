import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { AppConfig, CloudService } from './CloudService';
import { AppEnvironment } from './AppEnvironment';

class CachedConfig {
  apiBase: string = AppEnvironment.API_BASE;
  schemaVersion: number = 2;
  fetchedAt: number = 0;
  config: AppConfig = new AppConfig();
}

export class AppConfigService {
  static async load(context: common.Context): Promise<AppConfig> {
    const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_public_config' });
    const raw = await prefs.get('config', '') as string;
    let cached = new CachedConfig();
    if (raw) {
      try {
        const value = JSON.parse(raw) as CachedConfig;
        if (value.schemaVersion === 2 && value.apiBase === AppEnvironment.API_BASE && Number.isFinite(value.fetchedAt)) {
          cached.config = AppConfig.fromCache(value.config); cached.fetchedAt = value.fetchedAt;
        }
      } catch (_) { /* 无效公开配置缓存不影响本地课表。 */ }
    }
    const age = Date.now() - cached.fetchedAt;
    if (cached.fetchedAt > 0 && age >= 0 && age < 86400000) { return cached.config; }
    try {
      return await AppConfigService.refresh(context);
    } catch (_) { return cached.config; }
  }

  static async refresh(context: common.Context): Promise<AppConfig> {
    const current = await new CloudService().fetchAppConfig();
    const next = new CachedConfig(); next.config = current; next.fetchedAt = Date.now();
    const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_public_config' });
    await prefs.put('config', JSON.stringify(next)); await prefs.flush(); return current;
  }
}
