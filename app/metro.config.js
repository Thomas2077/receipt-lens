// Learn more https://docs.expo.dev/guides/customizing-metro
const { getDefaultConfig } = require('expo/metro-config');

const config = getDefaultConfig(__dirname);

// @anthropic-ai/sdk 的 ESM 版本（.mjs）里有循环引用，Metro 按 ESM 加载时会报
// “Cannot access ... before initialization”。这里让 Metro 对这个包使用 CommonJS 版本（.js）。
const defaultResolveRequest = config.resolver.resolveRequest;
config.resolver.resolveRequest = (context, moduleName, platform) => {
  const resolve = defaultResolveRequest ?? context.resolveRequest;
  if (moduleName === '@anthropic-ai/sdk' || moduleName.startsWith('@anthropic-ai/sdk/')) {
    return resolve(
      // isESMImport: false 让 Metro 不自动加上 "import" 条件。
      { ...context, isESMImport: false, unstable_conditionNames: ['require', 'react-native', 'browser', 'default'] },
      moduleName,
      platform,
    );
  }
  return resolve(context, moduleName, platform);
};

module.exports = config;
