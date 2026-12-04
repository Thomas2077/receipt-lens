import { StyleSheet, type ImageStyle, type TextStyle, type ViewStyle } from 'react-native';
import { useStore } from './store';
import type { Theme } from './theme';

type NamedStyles<T> = { [P in keyof T]: ViewStyle | TextStyle | ImageStyle };

/** 当前界面风格。 */
export function useTheme(): Theme {
  return useStore().theme;
}

/**
 * 跟着主题变的样式表。用法：
 *
 *   const useStyles = makeStyles(({ palette }) => ({ title: { color: palette.text } }));
 *   function Screen() { const styles = useStyles(); ... }
 *
 * 每个主题只生成一次（按主题对象缓存）。
 */
export function makeStyles<T extends NamedStyles<T>>(build: (theme: Theme) => T): () => T {
  const cache = new WeakMap<Theme, T>();
  return function useStyles() {
    const theme = useTheme();
    let styles = cache.get(theme);
    if (!styles) {
      styles = StyleSheet.create(build(theme));
      cache.set(theme, styles);
    }
    return styles;
  };
}
