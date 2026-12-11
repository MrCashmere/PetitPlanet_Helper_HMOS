import { getNode } from '@ohos/hvigor';
import { hapTasks, OhosAppContext, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';

// 两个产品共享 default 目标，发布包使用产品名区分。
getNode(__filename)?.afterNodeEvaluate(node => {
  const app: OhosAppContext = node.getParentNode()?.getContext(OhosPluginId.OHOS_APP_PLUGIN);
  if (app.getCurrentProduct().getProductName() !== 'ag') return;

  const hap: OhosHapContext = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN);
  const profile = hap.getBuildProfileOpt();
  const target = profile.targets?.find(item => item.name === 'default');
  if (target) {
    target.output = { artifactName: 'entry-ag-signed' };
    hap.setBuildProfileOpt(profile);
  }
});

export default { system: hapTasks, plugins: [] };
