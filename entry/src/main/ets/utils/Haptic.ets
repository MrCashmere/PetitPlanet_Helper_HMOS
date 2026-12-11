import { vibrator } from '@kit.SensorServiceKit';

export class Haptic {

  static light(): void {
    try {
      const effect: vibrator.VibratePreset = {
        type: 'preset',
        effectId: 'haptic.effect.soft',
        count: 1
      };
      const attribute: vibrator.VibrateAttribute = {
        usage: 'touch'
      };
      vibrator.startVibration(effect, attribute).catch((): void => {
      });
    } catch (err) {
    }
  }

  static success(): void {
    try {
      const effect: vibrator.VibratePreset = {
        type: 'preset',
        effectId: 'haptic.notice.success',
        count: 1
      };
      const attribute: vibrator.VibrateAttribute = {
        usage: 'touch'
      };
      vibrator.startVibration(effect, attribute).catch((): void => {
      });
    } catch (err) {
    }
  }
}
