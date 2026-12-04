import { Directory, File, Paths } from 'expo-file-system';
import { Platform } from 'react-native';

/** 快捷指令把截图放在 Documents/shots（见 plugins/ShotIntent.swift）。返回最新的一张，旧的删掉。 */
export function takeLatestShot(): string | null {
  if (Platform.OS !== 'ios') return null;
  const folder = new Directory(Paths.document, 'shots');
  if (!folder.exists) return null;
  const files = folder
    .list()
    .filter((f): f is File => f instanceof File)
    .sort((a, b) => a.name.localeCompare(b.name));
  const latest = files.pop();
  for (const old of files) old.delete();
  return latest?.uri ?? null;
}

export function removeShot(uri: string): void {
  const file = new File(uri);
  if (file.exists) file.delete();
}
