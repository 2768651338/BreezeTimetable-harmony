import { appTasks, OhosAppContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { hvigor } from '@ohos/hvigor';
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';

interface SigningMaterial {
  storeFile: string;
  storePassword: string;
  keyAlias: string;
  keyPassword: string;
  signAlg: string;
  profile: string;
  certpath: string;
}

interface LocalSigning {
  name: string;
  type: string;
  material: SigningMaterial;
}

// Private material stays outside the tracked build profile. No generated source
// edits or credentials in logs are needed for either CLI or IDE builds.
hvigor.afterNodeEvaluate((node) => {
  const root = hvigor.getRootNode();
  // Configure the app before child modules capture their signing product.
  if (node.getNodePath() !== root.getNodePath()) { return; }
  const signingFile = path.join(root.getNodePath(), '.local', 'signing.json');
  if (!fs.existsSync(signingFile)) { return; }
  let signing: LocalSigning;
  try { signing = JSON.parse(fs.readFileSync(signingFile, 'utf8')) as LocalSigning; }
  catch (_) { throw new Error('本地签名配置不是有效 JSON，请检查 .local/signing.json'); }
  if (!signing || signing.name !== 'local' || signing.type !== 'HarmonyOS' || !signing.material) {
    throw new Error('本地签名配置缺少 local 名称、HarmonyOS 类型或签名材料');
  }
  const material = signing.material;
  const strings = [material.storeFile, material.storePassword, material.keyAlias, material.keyPassword, material.signAlg, material.profile, material.certpath];
  if (strings.some((value) => typeof value !== 'string' || !value.length)) { throw new Error('本地签名配置字段不完整'); }
  for (const file of [material.storeFile, material.profile, material.certpath]) {
    if (!path.isAbsolute(file) || !fs.statSync(file).isFile()) { throw new Error('本地签名材料必须指向实际存在的绝对文件路径'); }
  }
  const fingerprintFile = path.join(root.getNodePath(), '.local', 'signing-fingerprints.json');
  if (fs.existsSync(fingerprintFile)) {
    let expected: Record<string, string>;
    try { expected = JSON.parse(fs.readFileSync(fingerprintFile, 'utf8')) as Record<string, string>; }
    catch (_) { throw new Error('本地签名指纹配置不是有效 JSON'); }
    for (const field of ['storeFile', 'profile', 'certpath'] as const) {
      const fingerprint = expected?.[field];
      if (typeof fingerprint !== 'string' || !/^[a-fA-F0-9]{64}$/.test(fingerprint)) {
        throw new Error(`本地签名指纹配置缺少有效的 ${field} SHA-256`);
      }
      const actual = createHash('sha256').update(fs.readFileSync(material[field])).digest('hex');
      if (actual !== fingerprint.toLowerCase()) {
        throw new Error(`签名材料 ${field} 已变化；请先核对 SDK 与已验证材料，不能继续使用不匹配的签名。`);
      }
    }
  }
  const context = root.getContext(OhosPluginId.OHOS_APP_PLUGIN) as OhosAppContext;
  const profile = context.getBuildProfileOpt();
  const product = profile.app.products?.find((candidate) => candidate.name === 'default');
  if (!product) { throw new Error('找不到 default 产品，未应用本地签名'); }
  profile.app.signingConfigs = [signing];
  product.signingConfig = signing.name;
  context.setBuildProfileOpt(profile);
});

export default { system: appTasks, plugins: [] };
