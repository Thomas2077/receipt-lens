import type { AlertButton } from 'react-native';

/** 网页预览没有 Alert：依次问每个非取消按钮，确定就执行那个按钮（只用来测试界面）。 */
export function showDialog(title: string, message: string, buttons: AlertButton[] = [{ text: '好' }]): void {
  const actions = buttons.filter((b) => b.style !== 'cancel');
  if (actions.length <= 1) {
    if (actions.length === 0 || buttons.length === 1) {
      window.alert(`${title}\n\n${message}`);
      actions[0]?.onPress?.();
      return;
    }
  }
  for (const b of actions) {
    if (window.confirm(`${title}\n\n${message}\n\n选「${b.text}」吗？`)) {
      b.onPress?.();
      return;
    }
  }
}
