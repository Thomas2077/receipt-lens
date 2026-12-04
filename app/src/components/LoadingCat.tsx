import { Text, View } from 'react-native';
import Svg, { Circle, Ellipse, G, Path, Rect } from 'react-native-svg';
import { cycle, keyframes, pingPong, useClock } from '@/lib/anim';
import { useTheme } from '@/lib/useTheme';

/**
 * 识别小票时的动画（照着设计稿「识别中动画」做的）：
 * 狸花猫大饼站起来，两只前爪轮流扑从右上方伸过来的逗猫棒。
 * - 普通风格：木头逗猫棒 + 绿色羽毛。
 * - 赛博风格：戴透明护目镜、穿高科技夹克的猫，扑全息光球。
 * done 为 true 时：抓住逗猫棒，开心地跳三下。
 */
export function LoadingCat({ done }: { done: boolean }) {
  const theme = useTheme();
  const ms = useClock(!done);
  const doneMs = useClock(done);
  const m = motion(ms, doneMs, done);
  const p = theme.palette;
  return (
    <View style={{ alignItems: 'center', gap: 16 }}>
      {theme.neon ? (
        <Text style={[{ fontFamily: theme.display, fontSize: 14, color: theme.accent, letterSpacing: 2 }, theme.glow(theme.accent, 8)]}>
          {done ? 'TARGET LOCKED' : 'SCANNING'}
        </Text>
      ) : null}
      <Svg width={300} height={340} viewBox="0 0 300 340" accessibilityLabel="大饼在扑逗猫棒">
        {theme.neon ? <CyberScene m={m} done={done} /> : <NormalScene m={m} done={done} />}
      </Svg>
      <View style={{ alignItems: 'center', gap: 6 }}>
        {done ? (
          theme.neon ? (
            <Text style={[{ fontFamily: theme.display, fontSize: 20, color: theme.accent3, letterSpacing: 2 }, theme.glow(theme.accent3, 10)]}>
              RECEIPT OK
            </Text>
          ) : (
            <Text style={{ fontSize: 22, fontWeight: '900', color: theme.accent }}>抓到啦！识别成功</Text>
          )
        ) : (
          <Text style={{ fontSize: 20, fontWeight: '900', color: p.text }}>
            正在识别小票{'.'.repeat(1 + (Math.floor(ms / 400) % 3))}
          </Text>
        )}
        <Text style={{ fontSize: 14, color: p.secondary }}>
          {done
            ? '马上进入确认页'
            : theme.neon
              ? '大饼开着护目镜扫描中，大约 10 秒'
              : '大饼帮你一件件看，大约 10 秒'}
        </Text>
      </View>
    </View>
  );
}

interface Motion {
  wand: string;
  toy: string;
  feather: string;
  sway: string;
  armL: string;
  armR: string;
  eyes: string;
  tail: string;
  hop: string;
  spark: number;
  beamOffset: number;
  ringA: number;
  ringB: number;
  pulse: number;
  padOffset: number;
}

/** 把设计稿里的 CSS 关键帧换算成每一帧的 SVG transform。 */
function motion(ms: number, doneMs: number, done: boolean): Motion {
  const c = cycle(ms, 2800);
  const dx = keyframes(c, [[0, -95], [0.07, -76], [0.5, 50], [0.57, 36], [1, -95]]);
  const dy = keyframes(c, [[0, 10], [0.07, -10], [0.5, 2], [0.57, -12], [1, 10]]);
  const rot = keyframes(c, [[0, 0], [0.07, -7], [0.5, 0], [0.57, 6], [1, 0]]);
  const armL = keyframes(c, [[0, -6], [0.05, -12], [0.22, 14], [0.5, 6], [0.78, 14], [1, -6]]);
  const armR = keyframes(c, [[0, -6], [0.28, -14], [0.5, 6], [0.55, 12], [0.72, -14], [1, -6]]);
  const look = pingPong(ms, 1400);
  const hopY = doneMs < 1650 ? keyframes((doneMs % 550) / 550, [[0, 0], [0.45, -22], [1, 0]]) : 0;
  return {
    // 抓住时逗猫棒停在头顶正上方，羽毛夹在两只爪子中间。
    wand: done ? 'translate(-25 -10)' : `translate(${dx} ${dy}) rotate(${rot} 330 -50)`,
    toy: done ? '' : `rotate(${-16 + 32 * pingPong(ms, 700)} 175 60)`,
    feather: done ? '' : `rotate(${((ms % 900) / 900) * 360} 175 94)`,
    sway: done ? '' : `rotate(${-5 + 10 * look} 150 322)`,
    armL: `rotate(${done ? 22 : armL} 112 222)`,
    armR: `rotate(${done ? -22 : armR} 188 222)`,
    eyes: done ? 'translate(0 -2)' : `translate(${-4 + 8 * look} -3)`,
    tail: `rotate(${-12 + 26 * pingPong(done ? doneMs : ms, 800)} 194 302)`,
    hop: `translate(0 ${hopY})`,
    spark: 0.4 + 0.75 * pingPong(doneMs, 800),
    beamOffset: -((ms / 400) * 8) % 8,
    ringA: ((ms % 1200) / 1200) * 360,
    ringB: -((ms % 1800) / 1800) * 360,
    pulse: 0.85 + 0.25 * pingPong(ms, 600),
    padOffset: -((ms / 2000) * 40) % 40,
  };
}

const star = (x: number, y: number, r: number) =>
  `M${x} ${y - r} L${x + r * 0.33} ${y - r * 0.33} L${x + r} ${y} L${x + r * 0.33} ${y + r * 0.33} L${x} ${y + r} L${x - r * 0.33} ${y + r * 0.33} L${x - r} ${y} L${x - r * 0.33} ${y - r * 0.33} Z`;

function Sparkles({ scale, colors }: { scale: number; colors: [string, string, string] }) {
  return (
    <G>
      <Path d={star(48, 166, 16 * scale)} fill={colors[0]} />
      <Path d={star(254, 131, 11 * scale)} fill={colors[1]} />
      <Path d={star(262, 211, 7 * scale)} fill={colors[2]} />
    </G>
  );
}

// MARK: - 普通风格

function NormalScene({ m, done }: { m: Motion; done: boolean }) {
  const ink = '#3B2F25';
  const fur = '#C8A77B';
  const pad = '#F3B6C4';
  return (
    <G>
      <Ellipse cx={150} cy={326} rx={80} ry={9} fill="#EADFCF" />

      <G transform={m.wand}>
        <Path d="M330 -50 L175 60" stroke="#6B4226" strokeWidth={5} strokeLinecap="round" />
        <Path d="M300 -29 L290 -22 M286 -19 L276 -12" stroke="#E8607E" strokeWidth={7} strokeLinecap="round" />
        <Circle cx={175} cy={60} r={3.5} fill="#6B4226" />
        <G transform={m.toy}>
          <Path d="M175 60 Q178 76 175 90" fill="none" stroke={ink} strokeWidth={1.6} />
          <Circle cx={175} cy={91} r={4} fill="#F2C14E" stroke={ink} strokeWidth={1.5} />
          <G transform={m.feather}>
            <Path d="M175 94 C161 96 151 108 153 122 C165 118 173 108 175 94 Z" fill="#9BE15D" stroke="#5E9A2A" strokeWidth={1.5} />
            <Path d="M175 94 C189 96 199 108 197 122 C185 118 177 108 175 94 Z" fill="#E4F25C" stroke="#9AAA22" strokeWidth={1.5} />
            <Path d="M175 94 C171 108 173 122 181 132 C185 118 183 104 175 94 Z" fill="#B8EB4A" stroke="#6E9E22" strokeWidth={1.5} />
          </G>
        </G>
      </G>

      <G transform={m.hop}>
        <G transform={m.sway}>
          <G transform={m.tail}>
            <Path d="M194 302 Q244 314 240 266 Q238 244 252 236" fill="none" stroke={ink} strokeWidth={18} strokeLinecap="round" />
            <Path d="M194 302 Q244 314 240 266 Q238 244 252 236" fill="none" stroke={fur} strokeWidth={11} strokeLinecap="round" />
            <Path d="M226 304 L230 296 M240 288 L247 284 M240 264 L248 262" stroke={ink} strokeWidth={3} strokeLinecap="round" />
          </G>
          <Ellipse cx={120} cy={294} rx={21} ry={26} fill={fur} stroke={ink} strokeWidth={4} />
          <Ellipse cx={180} cy={294} rx={21} ry={26} fill={fur} stroke={ink} strokeWidth={4} />
          <Ellipse cx={150} cy={258} rx={52} ry={62} fill={fur} stroke={ink} strokeWidth={4} />
          <Ellipse cx={150} cy={270} rx={30} ry={44} fill="#F3E4C8" />
          <Path
            d="M102 240 Q110 246 118 244 M100 260 Q108 266 116 264 M104 280 Q110 284 118 282 M198 240 Q190 246 182 244 M200 260 Q192 266 184 264 M196 280 Q190 284 182 282"
            fill="none"
            stroke={ink}
            strokeWidth={3.5}
            strokeLinecap="round"
          />
          <Ellipse cx={128} cy={318} rx={18} ry={9} fill={fur} stroke={ink} strokeWidth={3.5} />
          <Ellipse cx={172} cy={318} rx={18} ry={9} fill={fur} stroke={ink} strokeWidth={3.5} />
          <Path d="M122 314 V320 M130 314 V320 M166 314 V320 M174 314 V320" stroke={ink} strokeWidth={2} strokeLinecap="round" />

          <G transform="translate(70 90) scale(0.8)">
            <Path d="M44 82 L58 24 L96 56 Z" fill="#B08D63" stroke={ink} strokeWidth={4} strokeLinejoin="round" />
            <Path d="M156 82 L142 24 L104 56 Z" fill="#B08D63" stroke={ink} strokeWidth={4} strokeLinejoin="round" />
            <Path d="M56 64 L62 38 L80 54 Z" fill="#E7B3A3" />
            <Path d="M144 64 L138 38 L120 54 Z" fill="#E7B3A3" />
            <Ellipse cx={100} cy={110} rx={70} ry={58} fill={fur} stroke={ink} strokeWidth={4} />
            <Path d="M80 62 L88 80 L100 68 L112 80 L120 62" fill="none" stroke={ink} strokeWidth={5} strokeLinecap="round" strokeLinejoin="round" />
            <Path d="M91 55 L93 64 M109 55 L107 64" stroke={ink} strokeWidth={4} strokeLinecap="round" />
            <Path d="M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119" stroke={ink} strokeWidth={4} strokeLinecap="round" />
            <Ellipse cx={100} cy={134} rx={32} ry={22} fill="#F3E4C8" />
            <Ellipse cx={73} cy={104} rx={16} ry={17} fill="#D3DE5E" stroke="#2A221C" strokeWidth={3.5} />
            <Ellipse cx={127} cy={104} rx={16} ry={17} fill="#D3DE5E" stroke="#2A221C" strokeWidth={3.5} />
            <G transform={m.eyes}>
              <Ellipse cx={73} cy={105} rx={8} ry={11} fill="#1E1915" />
              <Ellipse cx={127} cy={105} rx={8} ry={11} fill="#1E1915" />
              <Circle cx={77} cy={99} r={3.5} fill="#FFFFFF" />
              <Circle cx={131} cy={99} r={3.5} fill="#FFFFFF" />
            </G>
            <Path d="M93 124 Q100 120 107 124 L100 132 Z" fill="#D88A7A" stroke={ink} strokeWidth={2.5} strokeLinejoin="round" />
            <Path d="M100 132 Q99 141 90 140 M100 132 Q101 141 110 140" fill="none" stroke={ink} strokeWidth={3} strokeLinecap="round" />
            <Path d="M66 132 L36 128 M66 138 L38 142 M134 132 L164 128 M134 138 L162 142" stroke={ink} strokeWidth={2} strokeLinecap="round" opacity={0.45} />
            <Path d="M52 154 Q100 184 148 154" fill="none" stroke="#C0392B" strokeWidth={9} strokeLinecap="round" />
            <Path
              d="M100 169 C108 166 113 172 110 177 C115 181 110 189 104 186 C101 190 95 190 93 186 C87 188 84 181 89 177 C86 171 93 166 100 169 Z"
              fill="#E8607E"
              stroke="#F2C14E"
              strokeWidth={2.5}
            />
          </G>

          <G transform={m.armL}>
            <Path d="M112 222 Q84 190 80 140" fill="none" stroke={ink} strokeWidth={22} strokeLinecap="round" />
            <Path d="M112 222 Q84 190 80 140" fill="none" stroke={fur} strokeWidth={15} strokeLinecap="round" />
            <Path d="M88 196 L96 192 M83 176 L91 174 M81 158 L89 158" stroke={ink} strokeWidth={2.5} strokeLinecap="round" />
            <Ellipse cx={80} cy={134} rx={12} ry={11} fill={fur} stroke={ink} strokeWidth={3.5} />
            <Ellipse cx={80} cy={137} rx={5} ry={4} fill={pad} />
            <Circle cx={73} cy={130} r={2.4} fill={pad} />
            <Circle cx={80} cy={127} r={2.4} fill={pad} />
            <Circle cx={87} cy={130} r={2.4} fill={pad} />
          </G>
          <G transform={m.armR}>
            <Path d="M188 222 Q216 190 220 140" fill="none" stroke={ink} strokeWidth={22} strokeLinecap="round" />
            <Path d="M188 222 Q216 190 220 140" fill="none" stroke={fur} strokeWidth={15} strokeLinecap="round" />
            <Path d="M212 196 L204 192 M217 176 L209 174 M219 158 L211 158" stroke={ink} strokeWidth={2.5} strokeLinecap="round" />
            <Ellipse cx={220} cy={134} rx={12} ry={11} fill={fur} stroke={ink} strokeWidth={3.5} />
            <Ellipse cx={220} cy={137} rx={5} ry={4} fill={pad} />
            <Circle cx={213} cy={130} r={2.4} fill={pad} />
            <Circle cx={220} cy={127} r={2.4} fill={pad} />
            <Circle cx={227} cy={130} r={2.4} fill={pad} />
          </G>
        </G>
      </G>

      {done ? (
        <G>
          <Sparkles scale={m.spark} colors={['#F2C14E', '#E8607E', '#A65E22']} />
          <Path d="M232 66 C232 60 240 58 242 64 C244 58 252 60 252 66 C252 74 242 78 242 82 C242 78 232 74 232 66 Z" fill="#E8607E" />
        </G>
      ) : null}
    </G>
  );
}

// MARK: - 赛博风格

function CyberScene({ m, done }: { m: Motion; done: boolean }) {
  const line = '#12102A';
  const fur = '#6B5E8C';
  const jacket = '#1A1530';
  const cyan = '#22E6F2';
  const magenta = '#FF3DA8';
  const lime = '#C6FF3D';
  const pad = '#FF8FC8';
  return (
    <G>
      <Ellipse cx={150} cy={324} rx={92} ry={12} fill="none" stroke={cyan} strokeWidth={2} opacity={0.55} />
      <Ellipse cx={150} cy={324} rx={72} ry={8} fill="none" stroke={magenta} strokeWidth={2} strokeDasharray="10 10" strokeDashoffset={m.padOffset} />

      <G transform={m.wand}>
        <Path d="M330 -50 L175 60" stroke="#8C88C8" strokeWidth={6} strokeLinecap="round" />
        <Path d="M276 -12 L268 -6 M244 11 L236 17 M212 34 L204 40" stroke={cyan} strokeWidth={9} strokeLinecap="round" opacity={0.9} />
        <Circle cx={175} cy={60} r={8} fill={lime} opacity={0.3} />
        <Circle cx={175} cy={60} r={5} fill={lime} />
        <G transform={m.toy}>
          <Path d="M175 64 V92" stroke={cyan} strokeWidth={2} strokeDasharray="4 4" strokeDashoffset={m.beamOffset} />
          <Circle cx={175} cy={108} r={22 * m.pulse} fill={cyan} opacity={0.12} />
          <Circle cx={175} cy={108} r={13 * m.pulse} fill="rgba(34,230,242,0.25)" stroke={cyan} strokeWidth={2.5} />
          <Circle cx={175} cy={108} r={5} fill="#F2F0FF" />
          <Ellipse cx={175} cy={108} rx={22} ry={7} fill="none" stroke={magenta} strokeWidth={2} transform={`rotate(${m.ringA} 175 108)`} />
          <Ellipse cx={175} cy={108} rx={8} ry={21} fill="none" stroke={lime} strokeWidth={1.6} transform={`rotate(${m.ringB} 175 108)`} />
        </G>
      </G>

      <G transform={m.hop}>
        <G transform={m.sway}>
          <G transform={m.tail}>
            <Path d="M194 302 Q244 314 240 266 Q238 244 252 236" fill="none" stroke={line} strokeWidth={18} strokeLinecap="round" />
            <Path d="M194 302 Q244 314 240 266 Q238 244 252 236" fill="none" stroke={fur} strokeWidth={11} strokeLinecap="round" />
            <Path d="M226 304 L230 296 M240 288 L247 284 M240 264 L248 262" stroke="#2A2445" strokeWidth={3} strokeLinecap="round" />
            <Circle cx={252} cy={236} r={5} fill={cyan} />
          </G>
          <Ellipse cx={120} cy={294} rx={21} ry={26} fill="#2A2048" stroke={line} strokeWidth={4} />
          <Ellipse cx={180} cy={294} rx={21} ry={26} fill="#2A2048" stroke={line} strokeWidth={4} />
          <Path d="M104 300 Q120 306 136 300 M164 300 Q180 306 196 300" fill="none" stroke={magenta} strokeWidth={2} />
          <Ellipse cx={128} cy={318} rx={19} ry={9} fill={jacket} stroke={cyan} strokeWidth={2.5} />
          <Ellipse cx={172} cy={318} rx={19} ry={9} fill={jacket} stroke={cyan} strokeWidth={2.5} />
          <Path d="M112 322 H144 M156 322 H188" stroke={magenta} strokeWidth={2.5} strokeLinecap="round" />

          <Path d="M98 230 Q96 204 122 198 L150 214 L178 198 Q204 204 202 230 L204 290 Q150 312 96 290 Z" fill={jacket} stroke={line} strokeWidth={4} strokeLinejoin="round" />
          <Path d="M98 236 L118 232 L120 292 Q106 290 97 286 Z M202 236 L182 232 L180 292 Q194 290 203 286 Z" fill={magenta} opacity={0.9} />
          <Path d="M150 214 L150 300" stroke={cyan} strokeWidth={3} />
          <Path d="M146 222 H154 M146 234 H154 M146 246 H154 M146 258 H154 M146 270 H154 M146 282 H154" stroke={cyan} strokeWidth={1.5} />
          <Rect x={160} y={236} width={22} height={12} rx={3} fill="#0A0A16" stroke={lime} strokeWidth={1.8} />
          <Path d="M164 242 H178" stroke={lime} strokeWidth={2} opacity={0.4 + 0.6 * m.pulse} />
          <Path d="M120 230 L122 290 M180 230 L178 290" stroke={cyan} strokeWidth={1.5} opacity={0.7} />
          <Path d="M104 292 Q150 312 196 292" fill="none" stroke={lime} strokeWidth={3} strokeLinecap="round" />
          <Path d="M112 200 L150 222 L188 200 L196 214 L150 238 L104 214 Z" fill="#2A2048" stroke={cyan} strokeWidth={2.5} strokeLinejoin="round" />

          <G transform="translate(70 90) scale(0.8)">
            <Path d="M44 82 L58 24 L96 56 Z" fill="#5A4E7A" stroke={line} strokeWidth={4} strokeLinejoin="round" />
            <Path d="M156 82 L142 24 L104 56 Z" fill="#5A4E7A" stroke={line} strokeWidth={4} strokeLinejoin="round" />
            <Path d="M56 64 L62 38 L80 54 Z" fill={magenta} />
            <Path d="M144 64 L138 38 L120 54 Z" fill={magenta} />
            <Circle cx={150} cy={58} r={4} fill={lime} />
            <Path d="M146 46 L152 50" stroke={cyan} strokeWidth={3} strokeLinecap="round" />
            <Ellipse cx={100} cy={110} rx={70} ry={58} fill={fur} stroke={line} strokeWidth={4} />
            <Path d="M80 62 L88 80 L100 68 L112 80 L120 62" fill="none" stroke="#2A2445" strokeWidth={5} strokeLinecap="round" strokeLinejoin="round" />
            <Path d="M91 55 L93 64 M109 55 L107 64" stroke="#2A2445" strokeWidth={4} strokeLinecap="round" />
            <Path d="M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119" stroke="#2A2445" strokeWidth={4} strokeLinecap="round" />
            <Ellipse cx={100} cy={134} rx={32} ry={22} fill="#9C92BE" />
            <Ellipse cx={73} cy={104} rx={16} ry={17} fill={lime} />
            <Ellipse cx={127} cy={104} rx={16} ry={17} fill={lime} />
            <G transform={m.eyes}>
              <Ellipse cx={73} cy={105} rx={5} ry={11} fill="#0A0A16" />
              <Ellipse cx={127} cy={105} rx={5} ry={11} fill="#0A0A16" />
              <Circle cx={77} cy={99} r={3} fill="#FFFFFF" />
              <Circle cx={131} cy={99} r={3} fill="#FFFFFF" />
            </G>
            <Path
              d="M44 92 Q44 82 56 82 H144 Q156 82 156 92 V112 Q156 126 140 126 H114 Q100 118 86 126 H60 Q44 126 44 112 Z"
              fill="rgba(34,230,242,0.26)"
              stroke={cyan}
              strokeWidth={3.5}
            />
            <Path d="M52 90 L66 90 M130 90 H148" stroke="#F2F0FF" strokeWidth={2.5} strokeLinecap="round" opacity={0.8} />
            <Path d="M132 116 H150 M138 110 H150 M50 116 L58 116" stroke={lime} strokeWidth={1.8} strokeLinecap="round" opacity={0.4 + 0.6 * m.pulse} />
            <Path d="M44 100 H30 M156 100 H170" stroke={cyan} strokeWidth={3} strokeLinecap="round" />
            <Path d="M93 128 Q100 124 107 128 L100 135 Z" fill={magenta} />
            <Path d="M100 135 Q99 143 90 142 M100 135 Q101 143 110 142" fill="none" stroke={line} strokeWidth={3} strokeLinecap="round" />
            <Path d="M66 134 L36 130 M66 140 L38 144 M134 134 L164 130 M134 140 L162 144" stroke={cyan} strokeWidth={2} strokeLinecap="round" opacity={0.7} />
          </G>

          <G transform={m.armL}>
            <Path d="M112 222 Q84 190 80 140" fill="none" stroke={line} strokeWidth={24} strokeLinecap="round" />
            <Path d="M112 222 Q86 192 81 156" fill="none" stroke="#2A2048" strokeWidth={17} strokeLinecap="round" />
            <Path d="M78 158 L91 154" stroke={cyan} strokeWidth={4} strokeLinecap="round" />
            <Path d="M96 196 L104 190" stroke={magenta} strokeWidth={3} strokeLinecap="round" />
            <Ellipse cx={80} cy={134} rx={12} ry={11} fill={fur} stroke={line} strokeWidth={3.5} />
            <Ellipse cx={80} cy={137} rx={5} ry={4} fill={pad} />
            <Circle cx={73} cy={130} r={2.4} fill={pad} />
            <Circle cx={80} cy={127} r={2.4} fill={pad} />
            <Circle cx={87} cy={130} r={2.4} fill={pad} />
          </G>
          <G transform={m.armR}>
            <Path d="M188 222 Q216 190 220 140" fill="none" stroke={line} strokeWidth={24} strokeLinecap="round" />
            <Path d="M188 222 Q214 192 219 156" fill="none" stroke="#2A2048" strokeWidth={17} strokeLinecap="round" />
            <Path d="M222 158 L209 154" stroke={cyan} strokeWidth={4} strokeLinecap="round" />
            <Path d="M204 196 L196 190" stroke={magenta} strokeWidth={3} strokeLinecap="round" />
            <Ellipse cx={220} cy={134} rx={12} ry={11} fill={fur} stroke={line} strokeWidth={3.5} />
            <Ellipse cx={220} cy={137} rx={5} ry={4} fill={pad} />
            <Circle cx={213} cy={130} r={2.4} fill={pad} />
            <Circle cx={220} cy={127} r={2.4} fill={pad} />
            <Circle cx={227} cy={130} r={2.4} fill={pad} />
          </G>
        </G>
      </G>

      {done ? <Sparkles scale={m.spark} colors={[lime, magenta, cyan]} /> : null}
    </G>
  );
}
