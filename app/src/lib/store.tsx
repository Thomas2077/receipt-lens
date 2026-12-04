import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { buildBackup, backupFileName, imageRefsOf, mergeData, type BackupData } from './backup';
import { shareBackupFile } from './backupIO';
import { pairsOf } from './duplicates';
import { deleteAllImages, deleteImage, imageExists, persistImage, readImageBase64, writeImageBase64 } from './images';
import { storage } from './storage';
import { ACCENTS, getTheme, type AccentKey, type Theme, type ThemeKey } from './theme';
import { productKey } from './translator';
import { isUncertain, newId, type DraftReceipt, type Income, type Receipt } from './types';

/** 所有数据都存在手机本地（SQLite 键值存储），不需要后台。 */
const KEY_RECEIPTS = 'receipts.v2';
const KEY_INCOMES = 'incomes.v1';
const KEY_IGNORED = 'duplicates.ignored.v1';
const KEY_SETTINGS = 'settings.v1';
/** 开发阶段存示例数据用的旧 key，启动时删掉。 */
const LEGACY_KEYS = ['receipts.v1'];

export interface Settings {
  monthlyBudget: number;
  accent: AccentKey;
  /** 界面风格：极简 / 赛博像素 */
  theme: ThemeKey;
}

const DEFAULT_SETTINGS: Settings = { monthlyBudget: 60_000, accent: 'green', theme: 'minimal' };

export interface SaveOptions {
  /** 发现重复时选了「合并」：用新小票覆盖这条已有记录（保留它的 ID 和日期）。 */
  mergeInto?: string;
  /** 合并后用的店名 */
  store?: string;
  /** 发现重复时选了「保留两张」：以后不再提醒这些组合。 */
  notDuplicateOf?: string[];
}

export type ImportMode = 'replace' | 'merge';

interface StoreValue {
  ready: boolean;
  receipts: Receipt[];
  incomes: Income[];
  /** 用户确认过「不是重复」的小票组合（pairKey） */
  ignoredDuplicates: Set<string>;
  settings: Settings;
  /** 当前界面风格（组件里用 useTheme()） */
  theme: Theme;
  accent: string;
  /** 正在确认中的识别结果（拍照 → 确认页之间传递）。 */
  draft: DraftReceipt | null;
  setDraft: (d: DraftReceipt | null) => void;
  saveDraft: (d: DraftReceipt, confirmed: boolean, opts?: SaveOptions) => Receipt;
  deleteReceipt: (id: string) => void;
  /** 「检查全部重复」里合并：保留 keepId 的数据，删掉其他几张（都留备份）。 */
  mergeExisting: (keepId: string, removeIds: string[], store: string) => void;
  undoMerge: (id: string) => void;
  ignoreDuplicates: (ids: string[]) => void;
  saveIncome: (i: Income) => void;
  deleteIncome: (id: string) => void;
  updateSettings: (patch: Partial<Settings>) => void;
  exportBackup: (includeImages: boolean) => Promise<{ images: number }>;
  importBackup: (data: BackupData, mode: ImportMode) => Promise<{ receipts: number; incomes: number; images: number }>;
  clearAll: () => void;
}

const StoreContext = createContext<StoreValue | null>(null);

const snapshot = (r: Receipt): Receipt => JSON.parse(JSON.stringify(r)) as Receipt;
const validAccent = (a: string): AccentKey | null => ACCENTS.find((x) => x.key === a)?.key ?? null;

export function StoreProvider({ children }: { children: ReactNode }) {
  const [ready, setReady] = useState(false);
  const [receipts, setReceipts] = useState<Receipt[]>([]);
  const [incomes, setIncomes] = useState<Income[]>([]);
  const [ignored, setIgnored] = useState<string[]>([]);
  const [settings, setSettings] = useState<Settings>(DEFAULT_SETTINGS);
  const [draft, setDraft] = useState<DraftReceipt | null>(null);
  const loaded = useRef(false);
  // 回调里要读最新的列表，又不想每次列表变化都换一个新函数。
  const receiptsRef = useRef<Receipt[]>([]);
  const incomesRef = useRef<Income[]>([]);
  const ignoredRef = useRef<string[]>([]);
  const settingsRef = useRef<Settings>(DEFAULT_SETTINGS);
  useEffect(() => {
    receiptsRef.current = receipts;
    incomesRef.current = incomes;
    ignoredRef.current = ignored;
    settingsRef.current = settings;
  }, [receipts, incomes, ignored, settings]);

  /** 把小票原图复制到文档目录，再把小票里的图片引用换成新位置（原图已经没了就清空）。 */
  const keepImage = useCallback(async (id: string, ref: string | null) => {
    let stored: string | null;
    try {
      stored = await persistImage(ref);
    } catch {
      return; // 复制失败就先留着原来的路径，下次启动再试。
    }
    if (stored === ref) return;
    setReceipts((list) => list.map((r) => (r.id === id && r.imageUri === ref ? { ...r, imageUri: stored } : r)));
  }, []);

  useEffect(() => {
    (async () => {
      try {
        await Promise.all(LEGACY_KEYS.map((k) => storage.remove(k).catch(() => {})));
        const [r, inc, ig, s] = await Promise.all([
          storage.get(KEY_RECEIPTS),
          storage.get(KEY_INCOMES),
          storage.get(KEY_IGNORED),
          storage.get(KEY_SETTINGS),
        ]);
        // 第一次打开时是空的，没有示例数据。
        const loadedReceipts = r ? (JSON.parse(r) as Receipt[]) : [];
        setReceipts(loadedReceipts);
        if (inc) setIncomes(JSON.parse(inc) as Income[]);
        if (ig) setIgnored(JSON.parse(ig) as string[]);
        if (s) setSettings({ ...DEFAULT_SETTINGS, ...(JSON.parse(s) as Partial<Settings>) });
        // 以前存在缓存目录里的原图，挪到不会被系统清掉的文档目录。
        for (const receipt of loadedReceipts) void keepImage(receipt.id, receipt.imageUri);
      } catch {
        setReceipts([]);
      } finally {
        loaded.current = true;
        setReady(true);
      }
    })();
  }, [keepImage]);

  useEffect(() => {
    if (loaded.current) storage.set(KEY_RECEIPTS, JSON.stringify(receipts)).catch(() => {});
  }, [receipts]);
  useEffect(() => {
    if (loaded.current) storage.set(KEY_INCOMES, JSON.stringify(incomes)).catch(() => {});
  }, [incomes]);
  useEffect(() => {
    if (loaded.current) storage.set(KEY_IGNORED, JSON.stringify(ignored)).catch(() => {});
  }, [ignored]);
  useEffect(() => {
    if (loaded.current) storage.set(KEY_SETTINGS, JSON.stringify(settings)).catch(() => {});
  }, [settings]);

  const ignoreDuplicates = useCallback((ids: string[]) => {
    const pairs = pairsOf(ids);
    if (pairs.length) setIgnored((list) => [...new Set([...list, ...pairs])]);
  }, []);

  const saveDraft = useCallback(
    (d: DraftReceipt, confirmed: boolean, opts: SaveOptions = {}): Receipt => {
      const target = opts.mergeInto ? receiptsRef.current.find((r) => r.id === opts.mergeInto) : undefined;
      const receipt: Receipt = {
        id: target?.id ?? d.id ?? newId(),
        store: (opts.store ?? d.store).trim() || '未知店铺',
        // 合并时保留旧记录所在的日期位置。
        date: target?.date ?? d.date,
        paymentMethod: d.paymentMethod,
        imageUri: d.imageUri,
        printedTotal: d.printedTotal,
        isConfirmed: confirmed,
        // 确定的商品并入商品主表（用归一化日文名做统一 ID）。
        items: d.items.map((i) => ({ ...i, productId: isUncertain(i) ? null : productKey(i.originalName) })),
      };
      if (target) receipt.mergeBackup = { at: new Date().toISOString(), previous: snapshot(target), removed: [] };
      else if (d.mergeBackup) receipt.mergeBackup = d.mergeBackup;
      setReceipts((list) => [receipt, ...list.filter((r) => r.id !== receipt.id)]);
      if (opts.notDuplicateOf?.length) ignoreDuplicates([receipt.id, ...opts.notDuplicateOf]);
      void keepImage(receipt.id, receipt.imageUri);
      return receipt;
    },
    [keepImage, ignoreDuplicates],
  );

  const deleteReceipt = useCallback((id: string) => {
    const r = receiptsRef.current.find((x) => x.id === id);
    if (r) for (const ref of imageRefsOf(r)) deleteImage(ref);
    setReceipts((list) => list.filter((x) => x.id !== id));
  }, []);

  const mergeExisting = useCallback((keepId: string, removeIds: string[], store: string) => {
    setReceipts((list) => {
      const keep = list.find((r) => r.id === keepId);
      if (!keep) return list;
      const removed = list.filter((r) => removeIds.includes(r.id) && r.id !== keepId);
      const merged: Receipt = {
        ...keep,
        store: store.trim() || keep.store,
        mergeBackup: { at: new Date().toISOString(), previous: snapshot(keep), removed: removed.map(snapshot) },
      };
      const drop = new Set(removed.map((r) => r.id));
      return list.filter((r) => !drop.has(r.id)).map((r) => (r.id === keepId ? merged : r));
    });
  }, []);

  const undoMerge = useCallback(
    (id: string) => {
      const current = receiptsRef.current.find((r) => r.id === id);
      const backup = current?.mergeBackup;
      if (!current || !backup) return;
      const restored = [backup.previous, ...backup.removed];
      // 新小票的图片在撤销后没人用了就删掉。
      const stillUsed = new Set(restored.flatMap(imageRefsOf));
      if (current.imageUri && !stillUsed.has(current.imageUri)) deleteImage(current.imageUri);
      const restoredIds = new Set(restored.map((r) => r.id));
      setReceipts((list) => [...restored, ...list.filter((r) => r.id !== id && !restoredIds.has(r.id))]);
      // 撤销说明它们不是同一张小票，以后别再提醒。
      ignoreDuplicates(restored.map((r) => r.id));
    },
    [ignoreDuplicates],
  );

  const saveIncome = useCallback(
    (income: Income) => setIncomes((list) => [income, ...list.filter((i) => i.id !== income.id)]),
    [],
  );
  const deleteIncome = useCallback((id: string) => setIncomes((list) => list.filter((i) => i.id !== id)), []);
  const updateSettings = useCallback((patch: Partial<Settings>) => setSettings((s) => ({ ...s, ...patch })), []);

  const exportBackup = useCallback(async (includeImages: boolean) => {
    const list = receiptsRef.current;
    const images: Record<string, string> = {};
    if (includeImages) {
      for (const ref of new Set(list.flatMap(imageRefsOf))) {
        const data = await readImageBase64(ref);
        if (data) images[ref] = data;
      }
    }
    const json = buildBackup({
      receipts: list,
      incomes: incomesRef.current,
      settings: settingsRef.current,
      ignoredDuplicates: ignoredRef.current,
      images,
    });
    await shareBackupFile(backupFileName(new Date(), includeImages), json);
    return { images: Object.keys(images).length };
  }, []);

  const importBackup = useCallback(async (data: BackupData, mode: ImportMode) => {
    let images = 0;
    for (const [ref, base64] of Object.entries(data.images)) if (await writeImageBase64(ref, base64)) images += 1;
    // 备份里没带图片、手机上也没有这张图时，就不显示图片了（小票数据不受影响）。
    const fix = (r: Receipt): Receipt => (r.imageUri && !imageExists(r.imageUri) ? { ...r, imageUri: null } : r);
    const incoming = { ...data, receipts: data.receipts.map(fix) };
    if (mode === 'replace') {
      setReceipts(incoming.receipts);
      setIncomes(incoming.incomes);
      setIgnored(incoming.ignoredDuplicates);
      const accent = incoming.settings ? validAccent(incoming.settings.accent) : null;
      if (incoming.settings) {
        setSettings({
          ...settingsRef.current,
          monthlyBudget: incoming.settings.monthlyBudget,
          accent: accent ?? settingsRef.current.accent,
        });
      }
      return { receipts: incoming.receipts.length, incomes: incoming.incomes.length, images };
    }
    const merged = mergeData(
      { receipts: receiptsRef.current, incomes: incomesRef.current, ignoredDuplicates: ignoredRef.current },
      incoming,
    );
    setReceipts(merged.receipts);
    setIncomes(merged.incomes);
    setIgnored(merged.ignoredDuplicates);
    return { ...merged.added, images };
  }, []);

  const clearAll = useCallback(() => {
    deleteAllImages();
    setReceipts([]);
    setIncomes([]);
    setIgnored([]);
  }, []);

  const ignoredSet = useMemo(() => new Set(ignored), [ignored]);
  const theme = getTheme(settings.theme, settings.accent);

  const value = useMemo<StoreValue>(
    () => ({
      ready,
      receipts,
      incomes,
      ignoredDuplicates: ignoredSet,
      settings,
      theme,
      accent: theme.accent,
      draft,
      setDraft,
      saveDraft,
      deleteReceipt,
      mergeExisting,
      undoMerge,
      ignoreDuplicates,
      saveIncome,
      deleteIncome,
      updateSettings,
      exportBackup,
      importBackup,
      clearAll,
    }),
    [
      ready,
      receipts,
      incomes,
      ignoredSet,
      settings,
      theme,
      draft,
      saveDraft,
      deleteReceipt,
      mergeExisting,
      undoMerge,
      ignoreDuplicates,
      saveIncome,
      deleteIncome,
      updateSettings,
      exportBackup,
      importBackup,
      clearAll,
    ],
  );

  return <StoreContext.Provider value={value}>{children}</StoreContext.Provider>;
}

export function useStore(): StoreValue {
  const v = useContext(StoreContext);
  if (!v) throw new Error('useStore 必须在 StoreProvider 里使用');
  return v;
}

export const useAccent = () => useStore().accent;
