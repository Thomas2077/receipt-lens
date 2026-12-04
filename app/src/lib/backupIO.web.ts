import * as DocumentPicker from 'expo-document-picker';

/** 网页预览：直接下载 JSON 文件。 */
export async function shareBackupFile(name: string, json: string): Promise<void> {
  const url = URL.createObjectURL(new Blob([json], { type: 'application/json' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export async function pickBackupFile(): Promise<string | null> {
  const result = await DocumentPicker.getDocumentAsync({ type: '*/*', multiple: false });
  if (result.canceled || !result.assets?.length) return null;
  return (await fetch(result.assets[0].uri)).text();
}
