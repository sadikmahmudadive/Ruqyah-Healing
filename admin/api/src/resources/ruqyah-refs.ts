/**
 * What a Ruqyah guide topic may list: a Quran verse ("2:255") or one of the
 * prophetic duas the mobile app carries, by its hadith reference. Anything
 * else could not be opened by the app.
 */

/** Verses in each surah, 1 to 114 (from api.alquran.cloud/v1/meta; 6236 in all). */
const AYAH_COUNTS = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111,
  110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45,
  83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55,
  78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20,
  56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21,
  11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
];

/**
 * The duas in the app's catalogue (lib/services/ruqyah_api_service.dart),
 * keyed as the app keys them. Keep in step with that file.
 */
export const DUA_REFS = [
  'Sahih Muslim 2186',
  'Sahih Al-Bukhari 5743',
  'Sahih Muslim 2202',
  'Sahih Al-Bukhari 3371',
  'Sunan Abi Dawood 5088',
  'Sahih Muslim 2708',
  "Jami' at-Tirmidhi 2083",
  'Sahih Al-Bukhari 6345',
];

export function isRuqyahRef(ref: string): boolean {
  if (DUA_REFS.includes(ref)) return true;
  const m = /^(\d{1,3}):(\d{1,3})$/.exec(ref);
  if (!m) return false;
  const surah = Number(m[1]);
  const ayah = Number(m[2]);
  return surah >= 1 && surah <= 114 && ayah >= 1 && ayah <= AYAH_COUNTS[surah - 1];
}

/**
 * Ids of the topics built into the app (lib/data/daily_ruqyah_guide.dart). A
 * document with one of these ids replaces, or with published off hides, that
 * topic. Keep in step with that file.
 */
export const BUILT_IN_TOPIC_IDS = [
  'complete',
  'protection',
  'evil_eye',
  'sihr',
  'jinn',
  'shifa',
  'sakinah',
  'illness',
  'relief',
  'provision',
  'family',
];
