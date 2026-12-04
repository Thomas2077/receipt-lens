import { Directory, File, Paths } from 'expo-file-system';
import { newId } from './types';

/**
 * 小票原图的保存位置。
 *
 * 拍照/压缩后的图片在系统缓存目录（Caches）里，空间不够时 iOS 会清掉，所以保存小票时把图片复制到
 * 文档目录（Documents）。小票里只记相对路径「doc:receipt-images/xxx.jpg」，因为 App 重装或更新后
 * 数据目录的绝对路径可能会变。
 */
const PREFIX = 'doc:';
const FOLDER = 'receipt-images';

const isStored = (ref: string) => ref.startsWith(PREFIX);

function folder(): Directory {
  const dir = new Directory(Paths.document, FOLDER);
  if (!dir.exists) dir.create({ intermediates: true });
  return dir;
}

/** 给 <Image> 用的 URI。 */
export function resolveImage(ref: string | null): string | null {
  if (!ref) return null;
  if (!isStored(ref)) return ref;
  return new File(Paths.document, ref.slice(PREFIX.length)).uri;
}

/** 找到原来的文件：先按原路径找；找不到时（数据目录变了）按缓存目录里的相对位置再找一次。 */
function locate(uri: string): File | null {
  const direct = new File(uri);
  if (direct.exists) return direct;
  const marker = '/Library/Caches/';
  const at = uri.indexOf(marker);
  if (at >= 0) {
    const moved = new File(Paths.cache, uri.slice(at + marker.length));
    if (moved.exists) return moved;
  }
  return null;
}

/**
 * 把图片复制到文档目录，返回要存进小票的引用。已经保存过的原样返回；
 * 原图已经不在了（被系统清掉）就返回 null。
 */
export async function persistImage(ref: string | null): Promise<string | null> {
  if (!ref || isStored(ref)) return ref;
  const source = locate(ref);
  if (!source) return null;
  const name = `${newId()}.jpg`;
  await source.copy(new File(folder(), name));
  return `${PREFIX}${FOLDER}/${name}`;
}

/** 图片文件还在不在（导入没带图片的备份时用）。 */
export function imageExists(ref: string | null): boolean {
  const uri = resolveImage(ref);
  if (!uri) return false;
  try {
    return new File(uri).exists;
  } catch {
    return false;
  }
}

/** 导出备份用：读出图片的 base64。读不到返回 null。 */
export async function readImageBase64(ref: string): Promise<string | null> {
  const uri = resolveImage(ref);
  if (!uri) return null;
  try {
    const file = new File(uri);
    return file.exists ? await file.base64() : null;
  } catch {
    return null;
  }
}

/** 导入备份用：把 base64 图片写回文档目录。只接受「doc:receipt-images/...」这种引用。 */
export async function writeImageBase64(ref: string, base64: string): Promise<boolean> {
  if (!isStored(ref)) return false;
  const name = ref.slice(PREFIX.length + FOLDER.length + 1);
  if (!name || name.includes('/') || name.includes('..')) return false;
  try {
    const file = new File(folder(), name);
    if (file.exists) file.delete();
    file.create();
    await file.write(base64, { encoding: 'base64' });
    return true;
  } catch {
    return false;
  }
}

/** 删除小票时一起删掉它的原图。 */
export function deleteImage(ref: string | null): void {
  if (!ref || !isStored(ref)) return;
  try {
    const file = new File(Paths.document, ref.slice(PREFIX.length));
    if (file.exists) file.delete();
  } catch {
    // 删不掉就算了，不影响小票数据。
  }
}

/** 清空所有小票时删掉整个图片目录。 */
export function deleteAllImages(): void {
  try {
    const dir = new Directory(Paths.document, FOLDER);
    if (dir.exists) dir.delete();
  } catch {
    // 同上。
  }
}
