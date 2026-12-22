import fs from 'node:fs';
import path from 'node:path';
import { root } from './source-files.mjs';

const H_MODEL = 'entry/src/main/ets/models/NeighborGiftModels.ets';
const H_STORE = 'entry/src/main/ets/storage/NeighborGiftHistoryStore.ets';
const H_PAGE = 'entry/src/main/ets/pages/PlanetNeighborsPage.ets';
const H_NEIGHBORS = 'entry/src/main/ets/models/PlanetNeighbors.ets';
const H_GIFT_STORE = 'entry/src/main/ets/storage/PlanetGiftStore.ets';
const A_MODEL = 'SV_Android/app/src/main/java/com/cashmere/svt/model/NeighborGiftHistory.kt';
const A_STORE = 'SV_Android/app/src/main/java/com/cashmere/svt/store/NeighborGiftHistoryStore.kt';
const A_UI = 'SV_Android/app/src/main/java/com/cashmere/svt/ui/NeighborGifts.kt';
const A_FIELD_UI = 'SV_Android/app/src/main/java/com/cashmere/svt/ui/FieldGuides.kt';
const A_MAIN = 'SV_Android/app/src/main/java/com/cashmere/svt/MainActivity.kt';
const A_NEIGHBORS = 'SV_Android/app/src/main/java/com/cashmere/svt/model/PlanetNeighbors.kt';
const A_VALLEY_STORE = 'SV_Android/app/src/main/java/com/cashmere/svt/store/ValleyStore.kt';
const A_GUIDE_STORE = 'SV_Android/app/src/main/java/com/cashmere/svt/store/GuidebookRepository.kt';
const A_TEST = 'SV_Android/app/src/test/java/com/cashmere/svt/NeighborGiftHistoryTest.kt';

const read = (file) => fs.readFileSync(path.join(root, file), 'utf8');

function stripComments(source) {
  let output = '';
  let index = 0;
  while (index < source.length) {
    const char = source[index];
    const next = source[index + 1];
    if (char === '/' && next === '/') {
      index += 2;
      while (index < source.length && source[index] !== '\n') index += 1;
      continue;
    }
    if (char === '/' && next === '*') {
      index += 2;
      while (index < source.length && !(source[index] === '*' && source[index + 1] === '/')) {
        if (source[index] === '\n') output += '\n';
        index += 1;
      }
      index += 2;
      continue;
    }
    if (source.startsWith('"""', index)) {
      output += '"""';
      index += 3;
      while (index < source.length && !source.startsWith('"""', index)) {
        if (source[index] === '\\' && index + 1 < source.length) {
          output += source[index] + source[index + 1];
          index += 2;
          continue;
        }
        output += source[index];
        index += 1;
      }
      if (index < source.length) {
        output += '"""';
        index += 3;
      }
      continue;
    }
    if (char === '"' || char === "'" || char === '`') {
      const quote = char;
      output += char;
      index += 1;
      while (index < source.length) {
        const current = source[index];
        output += current;
        index += 1;
        if (current === '\\' && index < source.length) {
          output += source[index];
          index += 1;
          continue;
        }
        if (current === quote) break;
      }
      continue;
    }
    output += char;
    index += 1;
  }
  return output;
}

function stringLiterals(source) {
  const values = [];
  let index = 0;
  while (index < source.length) {
    if (source.startsWith('"""', index)) {
      const start = index + 3;
      const end = source.indexOf('"""', start);
      if (end < 0) break;
      values.push(source.slice(start, end));
      index = end + 3;
      continue;
    }
    const char = source[index];
    if (char !== '"' && char !== "'" && char !== '`') {
      index += 1;
      continue;
    }
    const quote = char;
    let value = '';
    index += 1;
    while (index < source.length) {
      const current = source[index];
      if (current === '\\' && index + 1 < source.length) {
        value += source[index + 1];
        index += 2;
        continue;
      }
      if (current === quote) {
        index += 1;
        break;
      }
      value += current;
      index += 1;
    }
    values.push(value);
  }
  return values;
}

function between(source, start, end) {
  const from = source.indexOf(start);
  if (from < 0) return '';
  const to = source.indexOf(end, from + start.length);
  return to < 0 ? source.slice(from) : source.slice(from, to);
}

function withoutImports(source) {
  return source.replace(/^\s*import\s+.*$/gm, '');
}

let passed = 0;
let failed = 0;
function check(condition, label) {
  if (condition) passed += 1;
  else {
    failed += 1;
    console.error('FAIL ' + label);
  }
}

const hasAndroid = fs.existsSync(path.join(root, A_MODEL));

const harmonyModel = read(H_MODEL);
const harmonyStore = read(H_STORE);
const harmonyPage = read(H_PAGE);
const harmonyNeighbors = read(H_NEIGHBORS);
const harmonyGiftStore = read(H_GIFT_STORE);

const headerFiles = hasAndroid ? [H_MODEL, H_STORE, H_PAGE, A_MODEL, A_STORE, A_UI] : [H_MODEL, H_STORE, H_PAGE];
for (const file of headerFiles) {
  const source = read(file);
  check(source.trimStart().startsWith('/**') && source.indexOf('*/') > 2, file + ' 文件头注释');
}

const hStoreCode = stripComments(harmonyStore);
const hModelCode = stripComments(harmonyModel);
const hPageCode = stripComments(harmonyPage);

check(/STORE_NAME\s*:\s*string\s*=\s*'starvalley_neighbor_gift_history'/.test(hStoreCode),
  'HarmonyOS 独立历史偏好文件');
check(/HISTORY_KEY\s*:\s*string\s*=\s*'history\.v1'/.test(hStoreCode), 'HarmonyOS 独立历史数据键');
check(!/\bPlanetGiftStore\b|\bAppSettingsStore\b|flushPending|svGift\.v1\.|neighbor_gifts_/.test(hStoreCode),
  'HarmonyOS 历史存储不复用旧标记或吞错 flushPending');
check(/await\s+prefs\.flush\s*\(\s*\)/.test(hStoreCode), 'HarmonyOS 写入等待真实 prefs.flush');
check(/lastPersistedRaw/.test(hStoreCode) && /deleteSync\(HISTORY_KEY\)/.test(hStoreCode),
  'HarmonyOS flush 失败恢复上次落盘原文');
check(/static\s+enqueue/.test(hStoreCode) && /queue\s*=\s*run\.then/.test(hStoreCode),
  'HarmonyOS 串行读改写队列');
check(/'svGift\.v1\.'\s*\+\s*person\.name/.test(harmonyGiftStore), 'HarmonyOS 旧标记键保持原样');

const neighborIds = ['yunguo', 'duojielang', 'yizuoqi', 'manman', 'safeili',
  'tika', 'hapeinuo', 'rebeier', 'mianduoli', 'heyu'];
check(neighborIds.every((id) => harmonyNeighbors.includes(`new PlanetNeighbor('${id}'`)) &&
  harmonyNeighbors.split('new PlanetNeighbor(').length - 1 === 10,
  'HarmonyOS 十位友邻显式稳定 ID');

const hFormat = between(hModelCode, 'export function formatGiftDateDisplay', 'export function normalizeGiftSearch');
check(hFormat.includes("'年'") && hFormat.includes("'月'") && hFormat.includes("'日'"),
  'HarmonyOS 界面日期统一为年月日');
check(hPageCode.includes('formatGiftDateDisplay(this.record.sentOn)') &&
  hPageCode.includes('formatGiftDateDisplay(this.sentOn)'), 'HarmonyOS 历史与表单使用格式化日期');
check(!/Text\s*\(\s*(?:this\.)?(?:record\.)?sentOn\b/.test(hPageCode),
  'HarmonyOS 界面不以原始 YYYY-MM-DD 作为展示文案');
check(/showDatePickerDialog\(/.test(hPageCode) && /localGiftDateKey\(value\)/.test(hPageCode) &&
  /next\s*<=\s*todayGiftDateKey\(\)/.test(hPageCode), 'HarmonyOS 日期选择按本地日历且禁用未来');
check(/normalize\('NFKC'\)/.test(hModelCode), 'HarmonyOS 搜索统一 NFKC 规范化');

check(/const\s+normalizedName|normalizedName/.test(hModelCode) &&
  /englishTerms/.test(hModelCode) && /aliasTerms/.test(hModelCode) &&
  /item\.nameEn/.test(hModelCode) && /recipe\.aliases/.test(hModelCode),
  'HarmonyOS 搜索覆盖名称、英名、学名与菜谱别名');
check(!/\btake\s*\(\s*12\s*\)|\bslice\s*\(\s*0\s*,\s*12\s*\)|\bsubList\s*\(\s*0\s*,\s*(?:12|Math\.min)/.test(hModelCode),
  'HarmonyOS 搜索不设固定十二条业务上限');
check(/for\s*\(const entry of this\.entries\)/.test(hModelCode), 'HarmonyOS 搜索扫描完整内存索引集合');
check(/normalized\.length\s*===\s*0/.test(hModelCode), 'HarmonyOS 空查询不扫描全库，一字起搜');
check(/item\.scope/.test(hModelCode) && /candidate\.badge/.test(hPageCode),
  'HarmonyOS 同名候选展示版本或收录区分标签');
check(/NeighborGiftSearchIndexCache/.test(hModelCode) &&
  /NEIGHBOR_GIFT_SEARCH_CACHE\.get/.test(hPageCode), 'HarmonyOS 内存索引复用');
check(!/fetch\s*\(|XMLHttpRequest|WebSocket|NetworkKit|@ohos\.net/.test(
  hModelCode + hPageCode + hStoreCode
), 'HarmonyOS 搜索与历史读写不引入网络能力');

const hQuick = between(hPageCode, 'private chooseQuick(', 'private openDatePicker(');
const hQuickGuard = hQuick.indexOf('if (exact.length === 1)');
check(hQuick.includes('this.selectedRef = null') &&
  hQuickGuard > hQuick.indexOf('this.selectedRef = null') &&
  hQuick.indexOf('this.selectedRef = {', hQuickGuard) > hQuickGuard,
  'HarmonyOS 快捷礼物仅唯一精确匹配时绑定');
check(hQuick.includes('exact.length === 1'), 'HarmonyOS 同名多命中不自动选择首条');

check(/await\s+NeighborGiftHistoryStore\.create/.test(hPageCode) &&
  /await\s+NeighborGiftHistoryStore\.update/.test(hPageCode) &&
  /await\s+NeighborGiftHistoryStore\.delete/.test(hPageCode) &&
  /await\s+NeighborGiftHistoryStore\.restore/.test(hPageCode),
  'HarmonyOS 四项写操作均等待真实落盘接口');
check(/await\s+NeighborGiftHistoryStore\.persist/.test(hStoreCode) &&
  /await\s+prefs\.flush/.test(hStoreCode), 'HarmonyOS 持久化驳回后才返回成功');
check(hPageCode.indexOf('await NeighborGiftHistoryStore.delete') <
  hPageCode.indexOf('this.undoRecord = removed'), 'HarmonyOS 删除落盘后才设置撤销目标');
check(hPageCode.indexOf('await NeighborGiftHistoryStore.restore') <
  hPageCode.indexOf('this.upsertLocal(restored)'), 'HarmonyOS 撤销恢复成功后才更新列表');

check(/undoRecord\s*:\s*NeighborGiftRecord\s*\|\s*null/.test(hPageCode) &&
  !/undoStack|undoQueue|deletedSnapshots/.test(hPageCode), 'HarmonyOS 撤销只保留单一快照');
check(hStoreCode.includes('existing !== undefined') && /document\.records\.find\(/.test(hStoreCode) &&
  /item\.id === record\.id/.test(hStoreCode), 'HarmonyOS 撤销恢复按 ID 幂等');

check(/MaterialSheetPanel\(/.test(hPageCode) && /SheetMaterialThickness\.THICK/.test(hPageCode) &&
  /\.focusable\(true\)/.test(hPageCode) && /\.focusOnTouch\(false\)/.test(hPageCode),
  'HarmonyOS 表单复用半模态并保证输入焦点安全');
check(/PlanetGuideLayout\(/.test(hPageCode) && !/FloatingTopTabOverlay/.test(hPageCode),
  'HarmonyOS 保留既有友邻页壳层且不新增顶部分段');

const hLiterals = stringLiterals(hPageCode).join('\n');
const forbiddenUi = [
  '离线不调用', '不调用游戏接口', '不验证游戏', '独立于', '仅用于核对',
  'schemaVersion', 'catalogRef', 'sentOn', 'createdAtMs', 'neighborId',
  'neighbor_gift_history_v1', 'history.v1', 'starvalley_neighbor_gift_history',
  'neighbor_gifts_', 'svGift.v1.', 'flushPending', 'toggleGift',
  'NFKC', '拼音', '白名单', '可赠送', '迁移', '时间戳', '未建模'
];
for (const term of forbiddenUi) {
  check(!hLiterals.includes(term), 'HarmonyOS 界面文案净度 ' + term);
}
check(!/(?:最多|仅|前)\s*12|只显示\s*12|12\s*条/.test(hLiterals),
  'HarmonyOS 界面不宣称固定十二条限制');
const requiredLabels = ['送礼记录', '记礼物', '编辑', '删除', '保存', '取消', '撤销',
  '今天', '昨天', '暂无送礼记录', '资料加载中', '图鉴暂不可用', '无匹配条目'];
for (const label of requiredLabels) {
  check(hLiterals.includes(label), 'HarmonyOS 功能文案 ' + label);
}

if (hasAndroid) {
  const androidModel = read(A_MODEL);
  const androidStore = read(A_STORE);
  const androidUi = read(A_UI);
  const androidFieldUi = read(A_FIELD_UI);
  const androidMain = read(A_MAIN);
  const androidNeighbors = read(A_NEIGHBORS);
  const androidValleyStore = read(A_VALLEY_STORE);
  const androidGuideStore = read(A_GUIDE_STORE);
  const androidTest = read(A_TEST);

  const aStoreCode = stripComments(androidStore);
  const aModelCode = stripComments(androidModel);
  const aUiCode = stripComments(androidUi);
  const aFieldCode = stripComments(androidFieldUi);

  check(/stringPreferencesKey\("neighbor_gift_history_v1"\)/.test(aStoreCode), 'Android 独立历史键');
  check(/dataStore\.edit\s*\{/.test(aStoreCode), 'Android 历史写入走 DataStore 原子 edit');
  check(/documentFor\(preferences\[historyKey\]\)/.test(aStoreCode) &&
    aStoreCode.includes('it.raw == raw') && aStoreCode.includes('parseNeighborGiftDocument(raw)'),
    'Android 写入事务内读取最新记录');
  check(!/\b(?:toggleGift|setGiftMarked)\b|\bValleyStore\b|neighbor_gifts_/.test(aStoreCode),
    'Android 历史存储不调用旧标记写入');
  check(/sortNeighborGiftRecords\(/.test(aStoreCode), 'Android 读取状态按共同契约排序');
  check(/stringSetPreferencesKey\("neighbor_gifts_\$name"\)/.test(androidValleyStore) &&
    /suspend fun setGiftMarked/.test(androidValleyStore) && !/\.toggle\(/.test(androidValleyStore), 'Android 保留旧标记键并写入明确目标状态');

  check(neighborIds.every((id) => androidNeighbors.includes(`PlanetNeighbor("${id}"`)) &&
    androidNeighbors.split('PlanetNeighbor("').length - 1 === 10,
    'Android 十位友邻显式稳定 ID');
  check(neighborIds.every((id) => harmonyNeighbors.includes(`'${id}'`)),
    '两端友邻 ID 使用同一组值');

  const aFormat = between(aModelCode, 'fun formatGiftDateDisplay', 'fun giftDateFromPickerMillis');
  check(aFormat.includes('"年"') && aFormat.includes('"月"') && aFormat.includes('"日"'),
    'Android 界面日期统一为年月日');
  check(aUiCode.includes('formatGiftDateDisplay(record.sentOn)') &&
    aUiCode.includes('formatGiftDateDisplay(sentOn)'), 'Android 历史与表单使用格式化日期');
  check(!/(?:Text|Label)\s*\(\s*(?:record\.)?sentOn\b/.test(aUiCode),
    'Android 界面不以原始 YYYY-MM-DD 作为展示文案');
  check(/Normalizer\.Form\.NFKC/.test(aModelCode) && /ZoneOffset\.UTC/.test(aModelCode) &&
    /giftDateFromPickerMillis/.test(androidUi) && /SelectableDates/.test(androidUi),
    'Android 日期选择按 UTC 还原选中日并禁用未来');

  check(/normalizedName/.test(aModelCode) && /englishTerms/.test(aModelCode) &&
    /aliasTerms/.test(aModelCode) && /listOf\(item\.nameEn,\s*item\.scientificName\)/.test(aModelCode) &&
    /recipe\.aliases/.test(aModelCode), 'Android 搜索覆盖名称、英名、学名与菜谱别名');
  check(!/\btake\s*\(\s*12\s*\)|\bslice\s*\(\s*0\s*,\s*12\s*\)|\bsubList\s*\(\s*0\s*,\s*(?:12|Math\.min)/.test(aModelCode),
    'Android 搜索不设固定十二条业务上限');
  check(/entries\.asSequence\(\)/.test(aModelCode), 'Android 搜索扫描完整内存索引集合');
  check(/normalized\.isEmpty\(\)/.test(aModelCode), 'Android 空查询不扫描全库，一字起搜');
  check(/item\.scope\.ifBlank/.test(aModelCode) && /candidate\.badge/.test(aUiCode),
    'Android 同名候选展示版本或收录区分标签');
  check(/giftSearchIndex\s*=\s*NeighborGiftSearchIndex\(/.test(androidGuideStore),
    'Android 资料加载时构建一次内存索引');
  check(!/fetch\s*\(|XMLHttpRequest|WebSocket|NetworkKit|@ohos\.net/.test(
    aModelCode + aUiCode + aStoreCode
  ), 'Android 搜索与历史读写不引入网络能力');

  const aQuick = between(aUiCode, 'val chooseQuick', 'val submit');
  const aQuickGuard = aQuick.indexOf('if (exact.size == 1)');
  check(aQuick.includes('selectedRef = null') &&
    aQuickGuard > aQuick.indexOf('selectedRef = null') &&
    aQuick.indexOf('selectedRef = GiftCatalogRef(', aQuickGuard) > aQuickGuard,
    'Android 快捷礼物仅唯一精确匹配时绑定');
  check(/exact\.size\s*==\s*1/.test(aQuick), 'Android 同名多命中不自动选择首条');

  check(/actions\.addGift|actions\.editGift/.test(aUiCode) && /actions\.deleteGift/.test(aFieldCode) &&
    /actions\.restoreGift/.test(aFieldCode), 'Android 界面通过可等待的独立历史动作写入');
  check(/suspend fun addGift/.test(androidMain) && /suspend fun editGift/.test(androidMain) &&
    /suspend fun deleteGift/.test(androidMain) && /suspend fun restoreGift/.test(androidMain),
    'Android Actions 四个历史写接口均为 suspend');
  check(aUiCode.indexOf('actions.addGift') < aUiCode.indexOf('onSaved(saved)') &&
    aUiCode.indexOf('actions.editGift') < aUiCode.indexOf('onSaved(saved)'),
    'Android 保存成功返回后才关闭表单');
  check(aFieldCode.indexOf('actions.deleteGift') < aFieldCode.indexOf('offerUndo(removed)'),
    'Android 删除成功返回后才开放撤销');
  check(!/LaunchedEffect\s*\(\s*giftHistory\s*,\s*undoRecord/.test(aFieldCode) &&
    !/giftHistory\.records\.any\s*\{[^}]*pendingId/.test(aFieldCode),
    'Android 禁止根据可能滞后的历史列表清除刚创建的撤销目标');

  check(/undoRecord\s+by\s+rememberSaveable\s*\(\s*stateSaver\s*=\s*NeighborGiftRecordSaver\s*\)\s*\{\s*mutableStateOf<NeighborGiftRecord\?>\(null\)/.test(aFieldCode) &&
    !/undoStack|undoQueue|deletedSnapshots/.test(aFieldCode), 'Android 撤销只保留单一快照');
  check(/restoreNeighborGiftInDocument/.test(aModelCode) &&
    /firstOrNull\s*\{\s*it\.id\s*==\s*snapshot\.id\s*\}/.test(aModelCode) &&
    /\bexisting\s*!=\s*null/.test(aModelCode), 'Android 撤销恢复按 ID 幂等');

  check(/ModalBottomSheet\(/.test(aUiCode) && /imePadding\(\)/.test(aUiCode) &&
    /navigationBarsPadding\(\)/.test(aUiCode) && /DatePickerDialog\(/.test(aUiCode),
    'Android 表单复用 ModalBottomSheet 与日期选择器');
  check(/GiftExtendedFab\s*\{/.test(androidFieldUi) && /ScreenFrame\(/.test(androidFieldUi) &&
    /ValleyTheme\(/.test(androidMain), 'Android 保留 ScreenFrame、ValleyTheme 与扩展 FAB');

  check((withoutImports(aUiCode).match(/\bLazyColumn\s*\(/g) ?? []).length === 1,
    'Android 仅表单候选使用独立 LazyColumn');
  const aRecordCard = between(aUiCode, 'internal fun NeighborGiftRecordCard', '@Composable\nprivate fun GiftCandidateCard');
  check(!aRecordCard.includes('LazyColumn'), 'Android 历史记录卡不嵌套 LazyColumn');
  check(!withoutImports(aFieldCode).includes('LazyColumn(') && /\bitems(?:Indexed)?\s*\(\s*personHistory\b/.test(aFieldCode),
    'Android 历史记录行交给 ScreenFrame 外层滚动');
  check(/items\(results,\s*key\s*=\s*\{\s*"\$\{it\.source\}:\$\{it\.id\}"\s*\}\)/.test(aUiCode),
    'Android 表单候选列表使用稳定来源 ID 键');

  const aLiterals = stringLiterals(aUiCode + '\n' + aFieldCode).join('\n');
  for (const term of forbiddenUi) {
    check(!aLiterals.includes(term), 'Android 界面文案净度 ' + term);
  }
  check(!/(?:最多|仅|前)\s*12|只显示\s*12|12\s*条/.test(aLiterals),
    'Android 界面不宣称固定十二条限制');
  for (const label of requiredLabels) {
    check(aLiterals.includes(label), 'Android 功能文案 ' + label);
  }

  check(/dateKeysAreStrictLocalCalendarDatesAndNeverAllowInvalidDrafts/.test(androidTest) &&
    /datePickerUsesUtcCalendarDatesWithoutLocalTimezoneDrift/.test(androidTest) &&
    /documentJsonRoundTripsAndRejectsDamageOrNewerSchema/.test(androidTest) &&
    /sameNameCrownRowsStayDistinctAndKeepTheirDisambiguatingScope/.test(androidTest) &&
    /flowerSearchReturnsTheCompleteDynamicResultSetWithoutTruncation/.test(androidTest),
    'Android 核心验收测试覆盖日期、时区、JSON、同名与全量搜索');
}

console.log('断言 ' + (passed + failed) + '，通过 ' + passed + '，失败 ' + failed);
process.exitCode = failed ? 1 : 0;
