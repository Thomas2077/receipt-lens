import { Pressable, ScrollView, Text } from 'react-native';
import { makeStyles, useTheme } from '@/lib/useTheme';

/** 一排可以横向滑动的标签按钮。value 为 null 表示「全部」。 */
export function TagChips<T extends string>({
  tags,
  value,
  onChange,
  allLabel = '全部',
}: {
  tags: { tag: T; count?: number }[];
  value: T | null;
  onChange: (t: T | null) => void;
  allLabel?: string;
}) {
  const theme = useTheme();
  const styles = useStyles();
  const chip = (key: string, label: string, active: boolean, onPress: () => void) => (
    <Pressable
      key={key}
      onPress={onPress}
      style={[styles.chip, active ? styles.active : null]}
      accessibilityRole="button"
      accessibilityState={{ selected: active }}
    >
      <Text style={{ color: active ? theme.palette.onAccent : theme.palette.text, fontSize: 14 }}>{label}</Text>
    </Pressable>
  );
  return (
    <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.row}>
      {chip('__all', allLabel, value === null, () => onChange(null))}
      {tags.map(({ tag, count }) =>
        chip(tag, count === undefined ? tag : `${tag} ${count}`, value === tag, () => onChange(value === tag ? null : tag)),
      )}
    </ScrollView>
  );
}

const useStyles = makeStyles(({ palette, accent }) => ({
  row: { gap: 8, paddingRight: 20 },
  chip: {
    minHeight: 36,
    paddingHorizontal: 14,
    borderRadius: 18,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
    justifyContent: 'center',
  },
  active: { backgroundColor: accent, borderColor: accent },
}));
