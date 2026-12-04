/** 网页预览没有文件系统：图片 URI 原样保存（只用来看界面）。 */
export function resolveImage(ref: string | null): string | null {
  return ref;
}

export async function persistImage(ref: string | null): Promise<string | null> {
  return ref;
}

export function imageExists(ref: string | null): boolean {
  return !!ref;
}

export async function readImageBase64(_ref: string): Promise<string | null> {
  return null;
}

export async function writeImageBase64(_ref: string, _base64: string): Promise<boolean> {
  return false;
}

export function deleteImage(_ref: string | null): void {}

export function deleteAllImages(): void {}
