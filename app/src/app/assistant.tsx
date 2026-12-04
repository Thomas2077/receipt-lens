import { useRef, useState } from 'react';
import {
  ActivityIndicator,
  KeyboardAvoidingView,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
  type ScrollViewInstance,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { CatAvatar } from '@/components/Cat';
import { HoldToTalk } from '@/components/HoldToTalk';
import { CircleButton, HBar, NavHeader, TextLink } from '@/components/ui';
import type { ChatRecord } from '@/lib/recordTools';
import { itemsTotal } from '@/lib/types';
import { ask, SUGGESTIONS, type Answer } from '@/lib/assistant';
import { askClaude, claudeConfigured, type ChatTurn } from '@/lib/claude';
import { yen } from '@/lib/format';
import { goBack } from '@/lib/nav';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';

type Message =
  | { id: number; role: 'user'; text: string }
  | { id: number; role: 'assistant'; answer: Answer; question: string; note?: string; records: Saved[] };

/** 大饼记下的一笔，留着它的 ID 好撤销。 */
interface Saved {
  id: string;
  kind: 'expense' | 'income';
  title: string;
  amount: number;
}

const plainText = (a: Answer) => a.segments.map((s) => (typeof s === 'string' ? s : s.bold)).join('');

/** 页面四：跟大饼对话，记账和查账。配置了 API Key 时用 Claude，否则（或出错时）用本地规则版（只能查账）。 */
export default function AssistantScreen() {
  const { receipts, settings, accent, saveDraft, saveIncome, deleteReceipt, deleteIncome } = useStore();
  const [undone, setUndone] = useState<string[]>([]);

  const save = (r: ChatRecord): Saved => {
    if (r.kind === 'income') {
      saveIncome(r.income);
      return { id: r.income.id, kind: 'income', title: r.income.note || r.income.category, amount: r.income.amount };
    }
    const saved = saveDraft(r.draft, true);
    return {
      id: saved.id,
      kind: 'expense',
      title: saved.items.map((i) => i.originalName).join('、'),
      amount: itemsTotal(saved.items),
    };
  };

  const undo = (s: Saved) => {
    if (s.kind === 'income') deleteIncome(s.id);
    else deleteReceipt(s.id);
    setUndone((u) => [...u, s.id]);
  };
  const { palette } = useTheme();
  const styles = useStyles();
  const [messages, setMessages] = useState<Message[]>([]);
  const [input, setInput] = useState('');
  const [thinking, setThinking] = useState(false);
  const scroll = useRef<ScrollViewInstance>(null);
  const nextId = useRef(0);

  const send = async (text: string) => {
    const question = text.trim();
    if (!question || thinking) return;
    const ctx = { receipts, budget: settings.monthlyBudget };
    setMessages((m) => [...m, { id: nextId.current++, role: 'user', text: question }]);
    setInput('');

    let answer: Answer;
    let note: string | undefined;
    const records: Saved[] = [];
    if (claudeConfigured) {
      setThinking(true);
      const history: ChatTurn[] = messages
        .filter((m): m is Extract<Message, { role: 'assistant' }> => m.role === 'assistant')
        .map((m) => ({
          question: m.question,
          // 告诉模型哪些已经记过，免得重复记。
          answer: plainText(m.answer) + m.records.map((r) => `（已记账：${r.title} ${yen(r.amount)}）`).join(''),
        }));
      try {
        answer = await askClaude(question, history, { ...ctx, onRecord: (r) => records.push(save(r)) });
      } catch (error) {
        const reason = error instanceof Error ? error.message : '出错了';
        // 已经记下了账再出错：只说明情况，不要换成离线回答。
        answer = records.length ? { segments: ['记好了，在下面。'], tools: [] } : ask(question, ctx);
        note = records.length ? reason : `${reason}（下面是离线回答，离线时不能记账）`;
      } finally {
        setThinking(false);
      }
    } else {
      answer = ask(question, ctx);
    }
    setMessages((m) => [...m, { id: nextId.current++, role: 'assistant', answer, question, note, records }]);
  };

  const asked = new Set(messages.filter((m) => m.role === 'user').map((m) => (m as { text: string }).text));
  const suggestions = SUGGESTIONS.filter((s) => !asked.has(s)).slice(0, 3);

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="跟大饼对话" onBack={goBack} right={<CatAvatar size={36} />} />
      <View style={styles.divider} />
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView
          ref={scroll}
          style={{ flex: 1 }}
          contentContainerStyle={{ padding: 20, gap: 12, flexGrow: 1 }}
          onContentSizeChange={() => scroll.current?.scrollToEnd({ animated: true })}
          keyboardShouldPersistTaps="handled"
        >
          {messages.length === 0 ? (
            <View style={[styles.bubble, styles.aiBubble]}>
              <Text style={styles.aiText}>
                喵～我是大饼，跟我说一声就能记账，比如「午饭花了 800」。也可以问我花了多少、预算还剩多少。{'\n'}
                想说话的话，点键盘上的麦克风。
                {claudeConfigured ? '' : '\n（还没配置 Claude API Key，现在只能离线查账）'}
              </Text>
            </View>
          ) : null}
          {messages.map((m) =>
            m.role === 'user' ? (
              <View key={m.id} style={[styles.bubble, styles.userBubble, { backgroundColor: accent }]}>
                <Text style={styles.userText}>{m.text}</Text>
              </View>
            ) : (
              <View key={m.id} style={{ gap: 6 }}>
                {m.note ? <Text style={styles.note}>{m.note}</Text> : null}
                <AssistantMessage answer={m.answer} accent={accent} />
                {m.records.map((r) => (
                  <View key={r.id} style={[styles.chart, styles.record]}>
                    <View style={{ flex: 1, gap: 2 }}>
                      <Text style={styles.chartTitle}>
                        {undone.includes(r.id) ? '已撤销' : r.kind === 'income' ? '已记收入' : '已记支出'}
                      </Text>
                      <Text style={styles.chartLabelWide} numberOfLines={2}>
                        {r.title} · {yen(r.amount)}
                      </Text>
                    </View>
                    {undone.includes(r.id) ? null : <TextLink title="撤销" onPress={() => undo(r)} />}
                  </View>
                ))}
              </View>
            ),
          )}
          {thinking ? (
            <View style={[styles.bubble, styles.aiBubble, { flexDirection: 'row', alignItems: 'center', gap: 8 }]}>
              <ActivityIndicator size="small" color={accent} />
              <Text style={{ color: palette.secondary, fontSize: 14 }}>大饼在翻账本…</Text>
            </View>
          ) : null}
          <View style={{ flex: 1 }} />
          <View style={styles.suggestions}>
            {suggestions.map((s) => (
              <Pressable key={s} onPress={() => send(s)} style={styles.suggestion} accessibilityRole="button">
                <Text style={{ fontSize: 13, color: palette.text }}>{s}</Text>
              </Pressable>
            ))}
          </View>
        </ScrollView>
        <HoldToTalk onText={send} disabled={thinking} />
        <View style={styles.inputBar}>
          <TextInput
            value={input}
            onChangeText={setInput}
            placeholder="跟大饼说点什么…"
            placeholderTextColor={palette.muted}
            style={styles.input}
            returnKeyType="send"
            onSubmitEditing={() => send(input)}
          />
          <CircleButton icon="arrow-up" filled label="发送" onPress={() => send(input)} disabled={!input.trim() || thinking} />
        </View>
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}

function AssistantMessage({ answer, accent }: { answer: Answer; accent: string }) {
  const { palette, mono } = useTheme();
  const styles = useStyles();
  const max = Math.max(1, ...(answer.chart?.bars.map((b) => b.value) ?? [1]));
  const isMoney = answer.chart ? !answer.chart.title.includes('次数') : true;
  return (
    <View style={{ gap: 10, maxWidth: '86%' }}>
      <View style={[styles.bubble, styles.aiBubble, { maxWidth: '100%' }]}>
        <Text style={styles.aiText}>
          {answer.segments.map((s, i) =>
            typeof s === 'string' ? (
              s
            ) : (
              <Text key={i} style={{ fontFamily: mono.bold }}>
                {s.bold}
              </Text>
            ),
          )}
        </Text>
      </View>
      {answer.chart ? (
        <View style={styles.chart}>
          <Text style={styles.chartTitle}>{answer.chart.title}</Text>
          {answer.chart.bars.map((b) => (
            <View key={b.label} style={styles.chartRow}>
              <Text style={styles.chartLabel} numberOfLines={1}>
                {b.label}
              </Text>
              <HBar fraction={b.value / max} color={b.highlight ? accent : palette.muted} height={8} />
              <Text style={styles.chartValue}>{isMoney ? yen(b.value) : `${b.value} 次`}</Text>
            </View>
          ))}
        </View>
      ) : null}
    </View>
  );
}

const useStyles = makeStyles(({ palette, mono, monoScale }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  divider: { height: StyleSheet.hairlineWidth, backgroundColor: palette.divider },
  bubble: { paddingHorizontal: 14, paddingVertical: 10, borderRadius: 18, maxWidth: '86%' },
  userBubble: { alignSelf: 'flex-end', borderBottomRightRadius: 6 },
  aiBubble: { alignSelf: 'flex-start', backgroundColor: palette.card, borderBottomLeftRadius: 6 },
  userText: { color: palette.onAccent, fontSize: 15, fontWeight: '600', lineHeight: 22 },
  aiText: { color: palette.text, fontSize: 15, lineHeight: 24 },
  chart: {
    backgroundColor: palette.card,
    borderRadius: 14,
    borderWidth: 1,
    borderColor: palette.divider,
    padding: 14,
    gap: 10,
  },
  chartTitle: { fontSize: 12, color: palette.secondary },
  record: { flexDirection: 'row', alignItems: 'center', maxWidth: '86%' },
  chartLabelWide: { fontSize: 14, color: palette.text },
  note: { fontSize: 12, color: palette.warning, alignSelf: 'flex-start' },
  chartRow: { flexDirection: 'row', alignItems: 'center', gap: 10 },
  chartLabel: { width: 72, fontSize: 13, color: palette.text },
  chartValue: { minWidth: 64, textAlign: 'right', fontFamily: mono.regular, fontSize: Math.round(13 * monoScale), color: palette.text },
  suggestions: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  suggestion: {
    minHeight: 44,
    paddingHorizontal: 14,
    borderRadius: 18,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
    justifyContent: 'center',
  },
  inputBar: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderTopWidth: StyleSheet.hairlineWidth,
    borderTopColor: palette.divider,
    backgroundColor: palette.card,
  },
  input: {
    flex: 1,
    minHeight: 44,
    borderRadius: 22,
    backgroundColor: palette.background,
    borderWidth: 1,
    borderColor: palette.divider,
    paddingHorizontal: 16,
    fontSize: 15,
    color: palette.text,
  },
}));
