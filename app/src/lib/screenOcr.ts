import { requireOptionalNativeModule } from 'expo';
import type { CurrencyCode } from './currency';

interface ScreenOcr {
  recognize(url: string, languages: string[]): Promise<string>;
}

// Expo Go 和网页里没有这个模块。
const native = requireOptionalNativeModule<ScreenOcr>('ScreenOcr');

export const ocrAvailable = !!native;

const LANGUAGES: Partial<Record<CurrencyCode, string[]>> = {
  JPY: ['ja-JP'],
  CNY: ['zh-Hans'],
  HKD: ['zh-Hant'],
  KRW: ['ko-KR'],
  EUR: ['de-DE', 'fr-FR', 'it-IT', 'es-ES'],
};

/** 本机识别图片文字：记账货币的语言排第一，中文、日文、英文兜底。 */
export async function readText(uri: string, currency: CurrencyCode): Promise<string> {
  if (!native) throw new Error('这个版本没有本地文字识别');
  const languages = [...new Set([...(LANGUAGES[currency] ?? ['en-US']), 'zh-Hans', 'ja-JP', 'en-US'])];
  return native.recognize(uri, languages);
}
