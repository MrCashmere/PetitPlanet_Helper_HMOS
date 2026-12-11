import { bundleManager, Configuration, ConfigurationConstant, UIAbility } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';
import { window } from '@kit.ArkUI';
import { Logger } from '../utils/Logger';
import { AppSettingsStore } from '../storage/AppSettingsStore';
import { setAppContext } from '../storage/AppContextHolder';
import { applyAppTheme, normalizeAccentKey, resolveAccentColor } from '../utils/DesignTokens';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;

  onCreate(): void {
    setAppContext(this.context);
    AppSettingsStore.init(this.context);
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
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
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
      await win.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: contentColor,
        navigationBarContentColor: contentColor
      });
    } catch (err) {
      Logger.warn(`系统栏配色未应用 ${err}`);
    }
  }

  onWindowStageCreate(stage: window.WindowStage): void {
    const win = stage.getMainWindowSync();
    this.mainWindow = win;
    win.setWindowLayoutFullScreen(true).catch((err: Error): void => {
      Logger.warn('窗口布局更新失败 ' + err.message);
    });
    this.updateSystemBars(AppStorage.get<boolean>('isDarkMode') ?? false);
    const updateInsets = (): void => {
      const ui = win.getUIContext();
      const system = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const nav = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      AppStorage.setOrCreate('statusBarHeight', ui.px2vp(system.topRect.height));
      AppStorage.setOrCreate('navigationBarHeight', ui.px2vp(Math.max(system.bottomRect.height, nav.bottomRect.height)));
    };
    stage.loadContent('pages/HomePage', (error) => {
      if (error?.code) {
        Logger.warn('首页加载失败 ' + error.code);
        return;
      }
      updateInsets();
      win.on('avoidAreaChange', updateInsets);
    });
  }

  onWindowStageDestroy(): void {
    this.mainWindow = null;
  }

  onForeground(): void { AppStorage.setOrCreate('appForeground', true); }
  onBackground(): void {
    AppStorage.setOrCreate('appForeground', false);
    AppSettingsStore.flushPending();
  }
}
