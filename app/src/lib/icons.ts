import type { Category, CategoryGroup } from './types';

/**
 * 像素图标（赛博像素风格用）。每个图标 12×12，每行一个字符串，每个字符一个像素。
 *
 * 调色板：. 不画，K 轮廓，W 白，C 纯白，R 红，G 绿，Y 黄，O 橙，o 深橙，P 紫，B 青，T 棕，t 深棕，S 灰紫。
 * 单色图标（UI_ICONS）里 # 是要画的格子，颜色由使用的地方决定。
 *
 * 食材图标来自「食材像素图标」设计稿，按生物学来源分类（见需求文档）。
 */
export const PIXEL_PALETTE: Record<string, string> = {
  K: '#1a1030',
  W: '#f5f5ff',
  C: '#ffffff',
  R: '#ff3d6e',
  G: '#6bff8f',
  Y: '#ffe066',
  O: '#ff9f3d',
  o: '#c46a12',
  P: '#b57bff',
  B: '#3ff3ff',
  T: '#d9a25f',
  t: '#9a6b3f',
  S: '#8c85b8',
};

export type PixelRows = readonly string[];

/** 食材图标（设计稿原样）。 */
export const FOOD_ICONS = {
  apple: [".....K.GG...","....KKKKK...","...KRRRRRK..","..KRRRRRRRK.",".KRWRRRRRRRK",".KRRRRRRRRRK",".KRRRRRRRRRK","..KRRRRRRRK.","..KKRRRRKK..","...KKKKKK...","............","............"],
  banana: ["........KKK.",".......KYYK.","......KYYYK.",".....KYYYYK.",".....KYYYK..","....KYYYK...","...KYYYK....","..KYYYK.....",".KYYYK......",".KYYK.......","KKKK........","............"],
  strawberry: ["..GG.GG.GG..","....KKKK....","...KRRRRK...","..KRWRRWRK..",".KRRRRRRRRK.",".KRWRRRRWRK.","..KRRRRRRK..","...KRRRRK...","....KRRK....",".....KK.....","............","............"],
  orange: ["......GG....","....KKKKK...","..KOOOOOOK..",".KOOOWOOOOK.",".KOOOOOOOOK.","KOOOOOOOOOOK","KOOOOOOOOOOK","KOOOOOOOOOOK",".KOOOOOOOOK.","..KOOOOOOK..","...KKKKKK...","............"],
  grape: [".....GG.....","...KPPPPK...","..KPWPPPPK..","..KPPPPPPK..","..KPPPPPPK..","...KPPPPK...","..KPPWPPPK..","..KPPPPPPK..","...KPPPPK...","....KPPK....",".....KK.....","............"],
  carrot: ["...G.G.G....","....GGG.....","....KOOK....","....KOOK....","...KOOOOK...","...KOOOOK...","...KOOOK....","..KOOoOK....","..KOOOoK....","...KOoK.....","....KoK.....",".....K......"],
  potato: ["..KKKKKKK...",".KTTTTTTTK..",".KTtTTTtTTK.","KTTTtTTTTTTK","KTTTTTtTTTTK","KTtTTTTTTTtK","KTTTTTTTTtTK",".KTTTtTTTTK.","..KTTTTTTK..","...KKKKKK...","............","............"],
  rice: ["...W..W..W..","..W..W...W..","....KWWWWK..","...KWWWWWWK.","..KWWWWWWWWK","KKKKKKKKKKKK","KSSSSSSSSSSK",".KSSSSSSSSK.","..KSSSSSSK..","...KKKKKK...","............","............"],
  bread: ["...KKKKKK...","..KTTTTTTK..",".KTTtTTtTTK.",".KTTTTTTTTK.","KTTtTTTTtTTK","KTTTTTTTTTTK","KTtTTTTTTtTK","KKKKKKKKKKKK",".KTTTTTTTTK.","..KKKKKKKK..","............","............"],
  drumstick: [".........KK.","........KWWK",".......KWWK.","......KTTK..",".....KTTTTK.","....KTTTTTTK","...KTTTTTTTK","..KTTTTTTTTK",".KTTTtTTTTTK",".KTtTTTTTTTK","..KKTTTTTKK.","....KKKKK..."],
  egg: ["....KKKKK...","...KTTTTTK..","..KTTTTTTTK.",".KTWTTTTTTTK",".KTTTTTTTTTK",".KTTTTTTTTTK",".KTtTTTTTTTK","..KTTTtTTTK.","...KTTTTTK..","....KKKKK...","............","............"],
  milk: ["..KKKKKKKK..","..KCCCCCCK..","..KCCCCCCK..","..KBBBBBBK..","..KBWWWWBK..","..KBWWWWBK..","..KBBBBBBK..","..KCCCCCCK..","..KCCCCCCK..","..KCCCCCCK..","..KKKKKKKK..","............"],
  // 设计稿里鱼只有 8 行，上下各补 2 行空白凑成 12×12。
  fish: ["............","............","...KKKKK....","..KBBBBBK..K",".KBWBBBBBK.K","KBBBBBBBBBKK","KBBBBBBBBKK.",".KBBBBBBBK.K","..KBBBBBK..K","...KKKKK....","............","............"],
} satisfies Record<string, PixelRows>;

/** App 里其他分类用的图标（同一套调色板和风格）。 */
export const GOODS_ICONS = {
  bottle: ["....KKKK....","....KSSK....","....KWWK....","...KWWWWK...","..KWWWWWWK..","..KBBBBBBK..","..KBWBBBBK..","..KBBBBBBK..","..KBBBBBBK..","..KBBBBBBK..","..KWWWWWWK..","...KKKKKK..."],
  fork: ["..R..R..R...","..R..R..R...","..R..R..R...","..R..R..R...","..RRRRRRR...","...RRRRR....",".....R......",".....R......",".....R......",".....R......",".....R......",".....R......"],
  box: ["............",".KKKKKKKKKK.",".KWWWWWWWWK.",".KSSSSSSSSK.",".KKKKKKKKKK.",".KWWWWWWWWK.",".KWWKKKKWWK.",".KWWWWWWWWK.",".KWWWWWWWWK.",".KWWWWWWWWK.",".KKKKKKKKKK.","............"],
  can: ["...KKKKKK...","..KSSSSSSK..","..KBBBBBBK..","..KBWBBBBK..","..KRRRRRRK..","..KRRRRRRK..","..KWWWWWWK..","..KRRRRRRK..","..KBBBBBBK..","..KBBBBBBK..","..KSSSSSSK..","...KKKKKK..."],
  candy: ["............","............",".K........K.",".YK.KKKK.KY.",".YYKPPPPKYY.",".YYKPWPPKYY.",".YYKPPPPKYY.",".YK.KKKK.KY.",".K........K.","............","............","............"],
  bus: ["............","..KKKKKKKK..",".KYYYYYYYYK.",".KYBBYYBBYK.",".KYBBYYBBYK.",".KYYYYYYYYK.",".KYYYYYYYYK.",".KRYYYYYYRK.",".KYYYYYYYYK.",".KKKKKKKKKK.","..KK....KK..","............"],
  shirt: ["............","..KKK..KKK..",".KPPPKKPPPK.","KPPPPPPPPPPK","KPPPPPPPPPPK",".KKPPPPPPKK.","..KPPPPPPK..","..KPPPPPPK..","..KPPPPPPK..","..KPPPPPPK..","..KKKKKKKK..","............"],
  tofu: ["............","............","..KKKKKKKK..","..KWWWWWWK..","..KCCCCCCK..","..KCCCCCCK..","..KCWCCCCK..","..KCCCCCCK..","..KCCCCCCK..","..KKKKKKKK..","............","............"],
  sauce: [".....RR.....",".....KK.....","....KttK....","....KttK....","...KttttK...","..KttttttK..","..KtYYYYtK..","..KtYRRYtK..","..KtYYYYtK..","..KttttttK..","..KttttttK..","...KKKKKK..."],
  coin: ["............","...KKKKKK...","..KYYYYYYK..",".KYYOOOOYYK.",".KYYOYYYYYK.",".KYYOOOOYYK.",".KYYYYYOYYK.",".KYYOOOOYYK.","..KYYYYYYK..","...KKKKKK...","............","............"],
} satisfies Record<string, PixelRows>;

export const COLOR_ICONS: Record<string, PixelRows> = { ...FOOD_ICONS, ...GOODS_ICONS };

/** 大类的代表图标。 */
export const GROUP_ICONS: Record<CategoryGroup, keyof typeof COLOR_ICONS> = {
  食材: 'carrot',
  零食饮料: 'candy',
  日用品: 'bottle',
  交通: 'bus',
  服装: 'shirt',
  外食: 'fork',
  其他: 'box',
};

/** 细分类（小票商品的标签）对应的图标。 */
export const CATEGORY_ICONS: Record<Category, keyof typeof COLOR_ICONS> = {
  肉类: 'drumstick',
  蛋: 'egg',
  蔬菜: 'carrot',
  豆制品: 'tofu',
  海鲜: 'fish',
  乳制品: 'milk',
  主食: 'rice',
  调味料: 'sauce',
  零食: 'candy',
  饮料: 'can',
  日用品: 'bottle',
  交通: 'bus',
  服装: 'shirt',
  外食: 'fork',
  税: 'coin',
  其他: 'box',
};

// MARK: - 单色功能图标

const mirror = (rows: PixelRows): PixelRows => rows.map((r) => [...r].reverse().join(''));
const transpose = (rows: PixelRows): PixelRows => rows.map((_, x) => rows.map((r) => r[x]).join(''));

const chevronLeft: PixelRows = ["............",".......##...","......##....",".....##.....","....##......","...##.......","...##.......","....##......",".....##.....","......##....",".......##...","............"];
const chevronRight = mirror(chevronLeft);

/** 按 Feather 图标名查像素版；没有像素版的继续用 Feather。 */
export const UI_ICONS: Record<string, PixelRows> = {
  home: [".....##.....","....####....","...######...","..########..",".##########.","############","..########..","..###..###..","..###..###..","..###..###..","..###..###..","..###..###.."],
  'trending-up': ["............","..........##","..........##",".......##.##",".......##.##","....##.##.##","....##.##.##",".##.##.##.##",".##.##.##.##",".##.##.##.##","############","............"],
  camera: ["............","....####....","...######...","############","############","#####..#####","####....####","####....####","#####..#####","############","############","............"],
  'message-square': ["............","############","#..........#","#..........#","#.##.##.##.#","#..........#","#..........#","############","..###.......","..##........","..#.........","............"],
  list: ["............","............","############","############","............","############","############","............","############","############","............","............"],
  settings: [".....##.....","..#.####.#..",".##########.","..###..###..",".###....###.","####....####","####....####",".###....###.","..###..###..",".##########.","..#.####.#..",".....##....."],
  calendar: ["..##....##..","############","############","#..........#","#.##.##.##.#","#.##.##.##.#","#..........#","#.##.##.##.#","#.##.##.##.#","#..........#","############","............"],
  'pie-chart': ["....####....","..########..",".#####.####.",".#####.####.","######.#####","######......","############","############",".##########.",".##########.","..########..","....####...."],
  'file-text': [".##########.",".##########.",".##......##.",".##########.",".##......##.",".##########.",".##......##.",".##########.",".##......##.",".##########.",".#.##.##.##.","............"],
  'chevron-left': chevronLeft,
  'chevron-right': chevronRight,
  'chevron-down': transpose(chevronRight),
  plus: ["............",".....##.....",".....##.....",".....##.....",".....##.....",".##########.",".##########.",".....##.....",".....##.....",".....##.....",".....##.....","............"],
  check: ["............","............","..........##",".........##.","........##..",".##....##...","..##..##....","...####.....","....##......","............","............","............"],
  x: ["............","............",".##......##.","..##....##..","...##..##...","....####....","....####....","...##..##...","..##....##..",".##......##.","............","............"],
  'trash-2': ["....####....","############","............",".##########.",".###.##.###.",".###.##.###.",".###.##.###.",".###.##.###.",".###.##.###.",".###.##.###.",".##########.","..########.."],
  'edit-2': [".........##.","........####",".......####.","......####..",".....####...","....####....","...####.....","..####......",".####.......",".###........",".##.........","............"],
  search: ["............","..#####.....",".##...##....",".#.....#....",".#.....#....",".#.....#....",".##...##....","..#####.....","......###...",".......###..","........###.","............"],
};
