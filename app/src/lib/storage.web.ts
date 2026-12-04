/** 网页预览：expo-sqlite 在浏览器里需要额外的跨域隔离响应头，这里直接用 localStorage。 */
export const storage = {
  get: async (key: string) => globalThis.localStorage?.getItem(key) ?? null,
  set: async (key: string, value: string) => {
    globalThis.localStorage?.setItem(key, value);
  },
  remove: async (key: string) => {
    globalThis.localStorage?.removeItem(key);
  },
};
