import { router } from 'expo-router';
import { useEffect } from 'react';
import { AppState } from 'react-native';
import { takeLatestShot } from '@/lib/shots';

/**
 * 发现快捷指令传来的截图就打开识别页。指令可能在 App 到前台之后才写完文件，
 * 所以在前台时每秒看一次（只是列一个小文件夹）。
 */
export function ShotWatcher() {
  useEffect(() => {
    let last = '';
    const check = () => {
      if (AppState.currentState !== 'active') return;
      const uri = takeLatestShot();
      if (!uri || uri === last) return;
      last = uri;
      router.push({ pathname: '/screenshots', params: { shot: uri } });
    };
    const timer = setInterval(check, 1000);
    return () => clearInterval(timer);
  }, []);
  return null;
}
