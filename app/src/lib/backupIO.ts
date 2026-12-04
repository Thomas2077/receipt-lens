import * as DocumentPicker from 'expo-document-picker';
import { File, Paths } from 'expo-file-system';
import * as Sharing from 'expo-sharing';

/** 把备份写成文件，再打开 iOS 分享菜单（存到「文件」/ iCloud Drive / AirDrop）。 */
export async function shareBackupFile(name: string, json: string): Promise<void> {
  if (!(await Sharing.isAvailableAsync())) throw new Error('这台设备不能打开分享菜单');
  const file = new File(Paths.cache, name);
  if (file.exists) file.delete();
  file.create();
  await file.write(json);
  await Sharing.shareAsync(file.uri, { mimeType: 'application/json', UTI: 'public.json', dialogTitle: '保存备份文件' });
}

/** 从「文件」App 里选一个备份文件，返回内容；用户取消时返回 null。 */
export async function pickBackupFile(): Promise<string | null> {
  const result = await DocumentPicker.getDocumentAsync({ type: '*/*', copyToCacheDirectory: true, multiple: false });
  if (result.canceled || !result.assets?.length) return null;
  const file = new File(result.assets[0].uri);
  try {
    return await file.text();
  } finally {
    try {
      file.delete();
    } catch {
      // 缓存里的副本删不掉也没关系。
    }
  }
}
