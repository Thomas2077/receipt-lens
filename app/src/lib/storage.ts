import Storage from 'expo-sqlite/kv-store';

/** 手机上用 SQLite 键值存储（数据只在本机）。网页预览用 storage.web.ts。 */
export const storage = {
  get: (key: string) => Storage.getItemAsync(key),
  set: (key: string, value: string) => Storage.setItemAsync(key, value),
  remove: (key: string) => Storage.removeItemAsync(key),
};
