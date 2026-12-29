import { bundleManager, Configuration, ConfigurationConstant, UIAbility } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { window } from '@kit.ArkUI';
import { Logger } from '../utils/Logger';
import { PlanetCodeStore } from '../storage/PlanetCodeStore';
import { AppSettingsStore } from '../storage/AppSettingsStore';
import { setAppContext } from '../storage/AppContextHolder';
import { applyAppTheme, normalizeAccentKey, resolveAccentColor } from '../utils/DesignTokens';

export default class EntryAbility extends UIAbility {
  private insetsListener: (() => void) | null = null;
  private mainWindow: window.Window | null = null;
  private codeTimer: number = -1;

  onCreate(): void {
    setAppContext(this.context);
    AppSettingsStore.init(this.context, (): void => {
      this.onConfigurationUpdate(this.context.config);
      AppStorage.setOrCreate('usedCodes', PlanetCodeStore.used());
      AppStorage.setOrCreate('giftRevision', (AppStorage.get<number>('giftRevision') ?? 0) + 1);
      AppStorage.setOrCreate('settingsRevision', (AppStorage.get<number>('settingsRevision') ?? 0) + 1);
    });
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      AppStorage.setOrCreate('selfBundleName', info.name);
      AppStorage.setOrCreate('selfVersionName', info.versionName);
      AppStorage.setOrCreate('selfVersionCode', info.versionCode);
    } catch (error) {
      Logger.warn(`应用版本信息读取失败 ${error}`);
    }
    AppStorage.setOrCreate('pagePerfLevel', 'extreme');
    AppStorage.setOrCreate('immersiveLightEnabled', false);
    AppStorage.setOrCreate('backgroundTintEnabled', true);
    AppStorage.setOrCreate('cardTintEnabled', false);
    AppStorage.setOrCreate('customAccentFullAccess', false);
    AppStorage.setOrCreate('darkModePreference', 'system');
    AppStorage.setOrCreate('floatingTopTabBar', true);
    AppStorage.setOrCreate('floatingBarUltraThin', false);
    AppStorage.setOrCreate('floatingBarGlassLens', true);
    AppStorage.setOrCreate('dockEnhanced', true);
    AppStorage.setOrCreate('dockGlassLevel', 1);
    AppStorage.setOrCreate('iconButtonSolid', true);
    AppStorage.setOrCreate('immersivePressGlow', true);
    AppStorage.setOrCreate('cardGlowTouch', false);
    AppStorage.setOrCreate('pageFadeTransition', false);
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (_) {
      Logger.warn('颜色模式设置失败');
    }
    this.onConfigurationUpdate(this.context.config);
  }

  onConfigurationUpdate(config: Configuration): void {
    const saved = AppSettingsStore.getString('accentKey', 'harmony');
    const key = normalizeAccentKey(saved);
    if (key !== saved) { AppSettingsStore.setString('accentKey', key); }
    AppStorage.setOrCreate('accentKey', key);
    const mode = config.colorMode;
    const dark = mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ||
      (mode !== ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT &&
        this.context.resourceManager.getConfigurationSync().colorMode === resourceManager.ColorMode.DARK);
    applyAppTheme(dark, resolveAccentColor(key, AppSettingsStore.getString('accentCustom', '')));
    this.updateSystemBars(dark);
  }

  private async updateSystemBars(dark: boolean): Promise<void> {
    const win = this.mainWindow;
    if (win === null) { return; }
    const contentColor = dark ? '#FFFFFF' : '#1A1A1A';
    try {
      if (deviceInfo.deviceType !== '2in1') {
        await win.setWindowSystemBarProperties({
          statusBarColor: '#00000000',
          navigationBarColor: '#00000000',
          statusBarContentColor: contentColor,
          navigationBarContentColor: contentColor
        });
      }
    } catch (err) {
      Logger.warn(`系统栏配色未应用 ${err}`);
    }
  }

  onWindowStageCreate(stage: window.WindowStage): void {
    try {
      const win = stage.getMainWindowSync();
      this.mainWindow = win;
      win.setWindowLayoutFullScreen(true).catch((err: Error): void => {
        Logger.warn('窗口布局更新失败 ' + err.message);
      });
      this.updateSystemBars(AppStorage.get<boolean>('isDarkMode') ?? false);
    } catch (_) {
      Logger.warn('主窗口初始化失败');
    }
    const win = this.mainWindow;
    stage.loadContent('pages/HomePage', (error) => {
      if (error?.code) {
        Logger.warn('首页加载失败 ' + error.code);
        return;
      }
      if (win === null || this.mainWindow !== win) { return; }
      const updateInsets = (): void => {
        if (this.mainWindow !== win) { return; }
        try {
          const ui = win.getUIContext();
          const system = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
          const nav = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
          AppStorage.setOrCreate('statusBarHeight', ui.px2vp(system.topRect.height));
          AppStorage.setOrCreate('navigationBarHeight', ui.px2vp(Math.max(system.bottomRect.height, nav.bottomRect.height)));
        } catch (_) {
          Logger.warn('窗口避让区域读取失败');
        }
      };
      updateInsets();
      try {
        win.on('avoidAreaChange', updateInsets);
        this.insetsListener = updateInsets;
      } catch (_) {
        Logger.warn('窗口避让区域监听失败');
      }
    });
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow !== null && this.insetsListener !== null) {
      try {
        this.mainWindow.off('avoidAreaChange', this.insetsListener);
      } catch (_) {
        Logger.warn('窗口避让区域取消监听失败');
      }
    }
    this.insetsListener = null;
    this.mainWindow = null;
  }

  onDestroy(): void {
    clearTimeout(this.codeTimer);
    AppSettingsStore.stopRetry();
  }

  // 首页和兑换码页共用一个时钟，回到前台时立即校准。
  private refreshCodeTime(): void {
    clearTimeout(this.codeTimer);
    const now = Date.now();
    AppStorage.setOrCreate('codeNowMs', now);
    this.codeTimer = setTimeout((): void => this.refreshCodeTime(), 60000 - now % 60000);
  }

  onForeground(): void {
    this.refreshCodeTime();
    AppStorage.setOrCreate('appForeground', true);
  }
  onBackground(): void {
    clearTimeout(this.codeTimer);
    AppStorage.setOrCreate('appForeground', false);
    AppSettingsStore.flushPending();
  }
}
