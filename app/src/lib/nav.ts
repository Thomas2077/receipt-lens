import { router } from 'expo-router';

/** 返回上一页；没有上一页时（比如直接打开链接）回到首页。 */
export function goBack() {
  if (router.canGoBack()) router.back();
  else router.replace('/');
}
