import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import type { ImagePickerAsset } from 'expo-image-picker';

const MAX_SIDE = 1568;

/** 缩小到长边 1568 像素（Claude 看图的推荐上限），上传更快、更省钱。 */
export async function shrinkImage(asset: Pick<ImagePickerAsset, 'uri' | 'width' | 'height'>):Promise<{ uri: string; base64: string }> {
  const context = ImageManipulator.manipulate(asset.uri);
  if (Math.max(asset.width, asset.height) > MAX_SIDE) {
    context.resize(asset.width >= asset.height ? { width: MAX_SIDE } : { height: MAX_SIDE });
  }
  const image = await (await context.renderAsync()).saveAsync({ format: SaveFormat.JPEG, compress: 0.8, base64: true });
  if (!image.base64) throw new Error('图片读取失败');
  return { uri: image.uri, base64: image.base64 };
}
