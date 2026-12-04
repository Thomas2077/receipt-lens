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
import { CircleButton, HBar, NavHeader } from '@/components/ui';
import { ask, SUGGESTIONS, type Answer } from '@/lib/assistant';
import { askClaude, claudeConfigured, type ChatTurn } from '@/lib/claude';
import { yen } from '@/lib/format';
import { goBack } from '@/lib/nav';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';

type Message =
  | { id: number; role: 'user'; text: string }
  | { id: number; role: 'assistant'; answer: Answer; question: string; note?: string };

const plainText = (a: Answer) => a.segments.map((s) => (typeof s === 'string' ? s : s.bold)).join('');

/** 页面四：AI 助手。配置了 API Key 时用 Claude 回答，否则（或出错时）用本地规则版。 */
export default function AssistantScreen() {
  const { receipts, settings, accent } = useStore();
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
    if (claudeConfigured) {
      setThinking(true);
      const history: ChatTurn[] = messages
        .filter((m): m is Extract<Message, { role: 'assistant' }> => m.role === 'assistant')
        .map((m) => ({ question: m.question, answer: plainText(m.answer) }));
      try {
        answer = await askClaude(question, history, ctx);
      } catch (error) {
        answer = ask(question, ctx);
        note = `${error instanceof Error ? error.message : '出错了'}（下面是离线回答）`;
      } finally {
        setThinking(false);
      }
    } else {
      answer = ask(question, ctx);
    }
    setMessages((m) => [...m, { id: nextId.current++, role: 'assistant', answer, question, note }]);
  };

  const asked = new Set(messages.filter((m) => m.role === 'user').map((m) => (m as { text: string }).text));
  const suggestions = SUGGESTIONS.filter((s) => !asked.has(s)).slice(0, 3);

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="AI 助手" onBack={goBack} />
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
                你好！我可以帮你查这个月花了多少、哪家超市最常去、某样东西哪家最便宜、预算还剩多少。
                {claudeConfigured ? '' : '\n（还没配置 Claude API Key，现在是离线回答）'}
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
              </View>
            ),
          )}
          {thinking ? (
            <View style={[styles.bubble, styles.aiBubble, { flexDirection: 'row', alignItems: 'center', gap: 8 }]}>
              <ActivityIndicator size="small" color={accent} />
              <Text style={{ color: palette.secondary, fontSize: 14 }}>正在查你的账本…</Text>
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
        <View style={styles.inputBar}>
          <TextInput
            value={input}
            onChangeText={setInput}
            placeholder="问问你的支出…"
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
