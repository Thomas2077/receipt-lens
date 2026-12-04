import { router } from 'expo-router';
import { useState } from 'react';
import { Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Card, Icon, NavHeader, SecondaryButton } from '@/components/ui';
import { BackupError, parseBackup, summarize, type BackupData } from '@/lib/backup';
import { pickBackupFile } from '@/lib/backupIO';
import { showDialog } from '@/lib/dialog';
import { findDuplicateGroups } from '@/lib/duplicates';
import { CURRENCIES, currencyName, homeInfo, moneyInput, parseMoney, type CurrencyCode } from '@/lib/currency';
import { fmt } from '@/lib/format';
import { goBack } from '@/lib/nav';
import { useStore, type ImportMode } from '@/lib/store';
import { getTheme, THEME_OPTIONS, type ThemeKey } from '@/lib/theme';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { CatAvatar, Paw } from '@/components/Cat';

export default function SettingsScreen() {
  const { settings, updateSettings, clearAll, receipts, incomes, exportBackup, importBackup, ignoredDuplicates, changeCurrency } = useStore();
  const theme = useTheme();
  const { palette, mono, monoScale } = theme;
  const styles = useStyles();
  const [budget, setBudget] = useState(moneyInput(settings.monthlyBudget));
  const [busy, setBusy] = useState(false);

  const runExport = async (withImages: boolean) => {
    setBusy(true);
    try {
      await exportBackup(withImages);
    } catch (e) {
      showDialog('导出失败', e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  };

  const exportData = () => {
    if (busy) return;
    showDialog('导出备份', '选择「包含图片」会把小票照片也放进备份文件，文件会大一些。导出后在分享菜单里选「存储到文件」或 AirDrop。', [
      { text: '取消', style: 'cancel' },
      { text: '包含图片', onPress: () => void runExport(true) },
      { text: '只导出数据', onPress: () => void runExport(false) },
    ]);
  };

  const runImport = async (data: BackupData, mode: ImportMode) => {
    try {
      const result = await importBackup(data, mode);
      // 导入后也检查一遍重复，只提示，不自动合并。
      const all = mode === 'replace' ? data.receipts : [...receipts, ...data.receipts.filter((r) => !receipts.some((x) => x.id === r.id))];
      const ignored = new Set([...ignoredDuplicates, ...data.ignoredDuplicates]);
      const groups = findDuplicateGroups(all, ignored);
      const msg = `${mode === 'replace' ? '已恢复' : '新加入'} ${result.receipts} 张小票、${result.incomes} 笔收入${
        result.images ? `、${result.images} 张图片` : ''
      }。`;
      if (groups.length) {
        showDialog('导入完成', `${msg}\n\n发现 ${groups.length} 组可能重复的小票，要现在检查吗？`, [
          { text: '以后再说', style: 'cancel' },
          { text: '去检查', onPress: () => router.push('/duplicates') },
        ]);
      } else {
        showDialog('导入完成', msg);
      }
    } catch (e) {
      showDialog('导入失败', e instanceof Error ? e.message : String(e));
    }
  };

  const importData = async () => {
    let text: string | null;
    try {
      text = await pickBackupFile();
    } catch (e) {
      showDialog('读取文件失败', e instanceof Error ? e.message : String(e));
      return;
    }
    if (text === null) return;
    let data: BackupData;
    try {
      data = parseBackup(text);
    } catch (e) {
      showDialog('文件格式不对', e instanceof BackupError ? e.message : '无法读取这个文件。');
      return;
    }
    const s = summarize(data, text);
    const range = s.from && s.to ? `${fmt.date(s.from)} ～ ${fmt.date(s.to)}` : '没有记录';
    showDialog(
      '从备份恢复？',
      [
        s.exportedAt ? `备份时间：${fmt.full(s.exportedAt)}` : null,
        `小票 ${s.receipts} 张，收入 ${s.incomes} 笔${s.images ? `，图片 ${s.images} 张` : '（不含图片）'}`,
        `日期范围：${range}`,
        '',
        '「合并」：保留手机上现有的数据，只加入备份里新的记录（按 ID 去重）。',
        `「覆盖」：删掉手机上现有的 ${receipts.length} 张小票和 ${incomes.length} 笔收入，换成备份里的。`,
      ]
        .filter((l) => l !== null)
        .join('\n'),
      [
        { text: '取消', style: 'cancel' },
        { text: '合并', onPress: () => void runImport(data, 'merge') },
        {
          text: '覆盖现有数据',
          style: 'destructive',
          onPress: () =>
            showDialog('确定覆盖？', '手机上现有的数据会被备份里的替换，不能恢复。', [
              { text: '取消', style: 'cancel' },
              { text: '覆盖', style: 'destructive', onPress: () => void runImport(data, 'replace') },
            ]),
        },
      ],
    );
  };

  const switchCurrency = (to: CurrencyCode) => {
    if (busy || to === settings.currency) return;
    const name = CURRENCIES[to].name;
    showDialog(`改用${name}记账？`, '历史记录按消费当天的汇率换算，预算按今天的汇率换算。原金额会保留，可以随时换回来。', [
      { text: '取消', style: 'cancel' },
      {
        text: '换算',
        onPress: () => {
          setBusy(true);
          changeCurrency(to)
            .catch((e) => showDialog('换算失败', e instanceof Error ? e.message : String(e)))
            .finally(() => setBusy(false));
        },
      },
    ]);
  };

  // 换了货币后，预算输入框跟着更新。
  const [shownCurrency, setShownCurrency] = useState(settings.currency);
  if (shownCurrency !== settings.currency) {
    setShownCurrency(settings.currency);
    setBudget(moneyInput(settings.monthlyBudget));
  }

  const commitBudget = () => {
    const n = parseMoney(budget);
    if (n > 0) updateSettings({ monthlyBudget: n });
    else setBudget(moneyInput(settings.monthlyBudget));
  };

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="设置" onBack={() => { commitBudget(); goBack(); }} />
      <ScrollView contentContainerStyle={{ padding: 20, gap: 20 }} keyboardShouldPersistTaps="handled" keyboardDismissMode="on-drag">
        <View style={{ gap: 8 }}>
          <Text style={styles.label}>界面风格</Text>
          <View style={{ flexDirection: 'row', gap: 12 }}>
            {THEME_OPTIONS.map((o) => (
              <ThemeOption
                key={o.key}
                themeKey={o.key}
                name={o.name}
                desc={o.desc}
                active={settings.theme === o.key}
                onPress={() => updateSettings({ theme: o.key })}
              />
            ))}
          </View>
        </View>

        <View style={{ gap: 8 }}>
          <Text style={styles.label}>记账货币{busy ? '（正在处理…）' : ''}</Text>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            {(Object.keys(CURRENCIES) as CurrencyCode[]).map((c) => (
              <Pressable
                key={c}
                onPress={() => switchCurrency(c)}
                accessibilityRole="button"
                accessibilityState={{ selected: c === settings.currency }}
                style={{
                  minHeight: 36,
                  justifyContent: 'center',
                  paddingHorizontal: 12,
                  borderRadius: 18,
                  borderWidth: 1,
                  borderColor: c === settings.currency ? theme.accent : palette.divider,
                  backgroundColor: c === settings.currency ? theme.accent : palette.card,
                }}
              >
                <Text style={{ color: c === settings.currency ? palette.onAccent : palette.text, fontSize: 14 }}>
                  {CURRENCIES[c].name}
                </Text>
              </Pressable>
            ))}
          </View>
        </View>

        <View style={{ gap: 8 }}>
          <Text style={styles.label}>每月预算（{currencyName(settings.currency)}）</Text>
          <Card style={{ paddingVertical: 4 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <Text style={{ fontFamily: mono.medium, fontSize: Math.round(18 * monoScale), color: palette.text }}>{homeInfo().symbol}</Text>
              <TextInput
                value={budget}
                onChangeText={setBudget}
                onEndEditing={commitBudget}
                onBlur={commitBudget}
                keyboardType={homeInfo().decimals ? 'decimal-pad' : 'number-pad'}
                returnKeyType="done"
                style={styles.budgetInput}
              />
            </View>
          </Card>
        </View>

        <View style={{ gap: 8 }}>
          <Text style={styles.label}>
            备份（共 {receipts.length} 张小票、{incomes.length} 笔收入，只保存在这台手机上。删除 App 或换手机前请先导出）
          </Text>
          <SecondaryButton title={busy ? '正在处理…' : '导出备份'} icon="upload" onPress={exportData} />
          <SecondaryButton title="从备份恢复" icon="download" onPress={importData} />
        </View>

        <View style={{ gap: 8 }}>
          <Text style={styles.label}>重复小票</Text>
          <SecondaryButton title="检查全部重复" icon="copy" onPress={() => router.push('/duplicates')} />
        </View>

        <View style={{ gap: 8 }}>
          <Text style={styles.label}>危险操作</Text>
          <SecondaryButton
            title="清空所有数据"
            icon="trash-2"
            onPress={() =>
              showDialog('清空所有数据？', '小票、收入和图片都会删除，不能恢复。建议先导出备份。', [
                { text: '取消', style: 'cancel' },
                { text: '清空', style: 'destructive', onPress: clearAll },
              ])
            }
          />
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}

/**
 * 风格选项：用那个风格自己的颜色和字体画一张小预览，不管当前是哪个风格都能看出区别。
 */
function ThemeOption({
  themeKey,
  name,
  desc,
  active,
  onPress,
}: {
  themeKey: ThemeKey;
  name: string;
  desc: string;
  active: boolean;
  onPress: () => void;
}) {
  const current = useTheme();
  const styles = useStyles();
  const t = getTheme(themeKey);
  const p = t.palette;
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="radio"
      accessibilityState={{ selected: active }}
      accessibilityLabel={`${name}风格`}
      style={[styles.option, active ? { borderColor: current.accent, borderWidth: 2 } : null, active ? current.glowBox : null]}
    >
      <View style={[styles.preview, { backgroundColor: p.background }]}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          <CatAvatar size={22} variant={themeKey} />
          <Text style={{ fontSize: 11, fontWeight: '900', color: p.text }}>大饼记账</Text>
        </View>
        <View style={[styles.previewCard, { backgroundColor: p.card }, t.cardFrame(true)]}>
          <Text style={{ fontSize: 9, color: p.secondary }}>本月支出</Text>
          <Text
            style={[{ fontFamily: t.mono.bold, fontSize: Math.round(17 * t.monoScale), color: p.amount }, t.glow(t.accent2, 6)]}
            numberOfLines={1}
          >
            ¥48,230
          </Text>
          <View style={{ height: 4, borderRadius: 2, backgroundColor: p.track, overflow: 'hidden', flexDirection: 'row' }}>
            <View style={{ width: '45%', backgroundColor: t.gradient ? t.gradient[0] : t.accent }} />
            <View style={{ width: '30%', backgroundColor: t.gradient ? t.gradient[1] : t.accent }} />
          </View>
        </View>
        <View style={{ flexDirection: 'row', gap: 6, alignItems: 'center' }}>
          <Paw size={12} color={t.accent} />
          <View style={{ flex: 1, height: 3, borderRadius: 2, backgroundColor: t.groupColors.食材 }} />
        </View>
      </View>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Icon name={active ? 'check-circle' : 'circle'} size={16} color={active ? current.accent : current.palette.muted} />
        <Text style={styles.optionName}>{name}</Text>
      </View>
      <Text style={styles.optionDesc}>{desc}</Text>
    </Pressable>
  );
}

const useStyles = makeStyles(({ palette, mono, monoScale }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  label: { fontSize: 13, color: palette.secondary },
  budgetInput: { flex: 1, minHeight: 48, fontFamily: mono.medium, fontSize: Math.round(18 * monoScale), color: palette.text },
  option: {
    flex: 1,
    gap: 8,
    padding: 10,
    borderRadius: 16,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
  },
  preview: { borderRadius: 10, padding: 8, gap: 8, overflow: 'hidden' },
  previewCard: { borderRadius: 8, padding: 8, gap: 4 },
  optionName: { fontSize: 15, fontWeight: '600', color: palette.text },
  optionDesc: { fontSize: 12, color: palette.secondary },
}));
