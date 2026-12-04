import { Alert, type AlertButton } from 'react-native';

/** 弹窗（手机上就是系统 Alert）。网页预览版在 dialog.web.ts。 */
export function showDialog(title: string, message: string, buttons: AlertButton[] = [{ text: '好' }]): void {
  Alert.alert(title, message, buttons);
}
