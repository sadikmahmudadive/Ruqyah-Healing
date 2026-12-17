# Ruqyah Pro: diagnosis feature extract

This folder extracts the self-assessment ("সমস্যা যাচাই") feature of **Ruqyah Pro 2.13.0** (`org.ruqyahbd.app`). It was rebuilt from the Dart AOT snapshot using the patched blutter output in `../decompiled/blutter`.

| Path | What it is |
|---|---|
| `DIAGNOSIS_SPEC.md` | **Full implementation spec**: data model, algorithms, every rule, all questions and all result texts |
| `dist/diagnosis_bundle.json` | **Portable single file** for your project: tests, normalised questions and result rules |
| `tools/build_spec.py` | Regenerates the spec and bundle |
| `data/*.json` | The 7 original question files, copied unchanged from the APK assets |
| `rules/results.json` | Every threshold, flag rule and result string (HTML and summary), pulled programmatically from the asm |
| `ruqyah_diagnosis.py` | Standalone reimplementation: question loading, scoring, result generation, API payload builder and CLI |
| `tools/extract_rules.py` | Regenerates `rules/results.json` from the blutter output |
| `tests/test_diagnosis.py` | Checks the rules and reimplementation against the decompiled logic |

```powershell
python ruqyah_diagnosis.py list
```
```powershell
python ruqyah_diagnosis.py run waswas --html out/result.html
```
```powershell
python ruqyah_diagnosis.py score general 0 2 1 0 2 2 0 1 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 --payload
```
```powershell
python -m unittest discover -s tests
```

---

## 1. Tests offered

The tests come from the const `DiagnosisEntry` / `DiagnosisProblem` objects in the snapshot.

| enum (index) | Title | Questions | Options | API `type` |
|---|---|---|---|---|
| general (0) | সমস্যা (অনির্দিষ্ট) যাচাই | `allQuestion.json` (32) | Yes / Sometimes / No | `general` |
| evilEye (1) | বদনজরের সমস্যা যাচাই | `eyeQuestions.json` (15) | Yes / Sometimes / No | `evilEye` |
| jinn (2) | জিন আক্রান্তের সমস্যা যাচাই | `jinnQuestions.json` (24) | Yes / Sometimes / No | `jinn` |
| magic (3) | যাদুর সমস্যা যাচাই | `magicQuestions.json` (18) | Yes / Sometimes / No | `magic` |
| waswas (4) | ওয়াসওয়াসার সমস্যা যাচাই | `waswasQuestions.json` (14) | Yes / Sometimes / No | `waswasa` |
| kidsV1 (5) | বাচ্চাদের সমস্যা যাচাই (০-২ বছর) | `kidsQuestionsV1.json` (6) | Yes / No | `kidsV1` |
| kidsV2 (6) | বাচ্চাদের সমস্যা যাচাই (২-১২ বছর) | `kidsQuestionsV2.json` (19) | Yes / No | `kidsV2` |

Question file format: `{"questions":[{"question": str, "options":[{"text": str, "value": V}]}]}`.
- For single-category tests, `V` is an int.
- For `general`, `V` is `{"evilEye","magic","jinn","waswas"}`, except the "No" option, which is a plain `0`.

`ArchiveRepository.loadDiagnosisQuestions` uses `loadLocalOrAsset`, so a synced local copy, if present, overrides the bundled asset. Question text is passed through `_clean()`; the reimplementation uses the text as is.

## 2. Flow (`DiagnosisTestScreen._answer`)

1. One question is shown at a time. Answering question *i* truncates the answer list to *i* entries, which supports going back, then appends `DiagnosisAnswer{question, optionText, optionValue}`.
2. After the last question:
   - **general:** start from `{evilEye:0, magic:0, jinn:0, waswas:0, kids:0}` and add every map-valued option per key.
   - **other tests:** a single running total of int values.
3. `_buildResultContent` dispatches on the enum index to a generator, after `toInt()`. The generator returns a record `(html, summary)`.
4. The result is saved to history (§6), and the screen is replaced by `DiagnosisResultScreen`.
5. The result screen shows the summary, the HTML, and "মোট প্রশ্ন: N টি (…)" stats, sorted Yes, Sometimes, No, other. It also offers copy and share. Sharing calls the API (§5) to get a link.

## 3. Single-category scoring (`DiagnosisResultGenerator`)

The first matching tier wins. Percentages are the wording used in the result text.

| Test | Tiers (score → wording) | Extra sections |
|---|---|---|
| evilEye (max 131) | **>110** 100%, **>80** 90%, **>60** 80%, **>50** 60%, **>30** 50%, **>20** 30%, **>10** 20%, **>0** 10%, else none | evil-eye ruqyah method if >0; "more info" and protection links always |
| jinn (max 202) | **≥190** very high, **≥120** 80%, **≥100** 60%, **≥80** 50%, **≥50** 40%, **≥30** moderate, **>0** some, else none | jinn-possession ruqyah block if ≥30; links and taweez note always |
| magic (max 160) | **≥150** 100%, **≥130** 90%, **≥110** 80%, **≥90** 70%, **≥80** 60%, **≥60** 50%, **≥40** 40%, **≥30** 30%, **≥20** 20%, **≥10** 10%, **≥7** 5%, **>0** low, else none | magic-ruqyah block if >10; links and taweez note always |
| waswas (max 126) | **≥90** affected, **≥50** high chance, **≥30** some chance, **≥10** small chance, **>0** low, else none | waswasa-treatment link if >0; links always |
| kidsV1 (max 50) | **>10** evil eye likely, **>0** unlikely (see a pediatrician), else none | shared parents' note always |
| kidsV2 (max 190) | **>35** jinn/magic possible (see a raqi), **≥15** multiple issues (do detox), else normal | shared parents' note always |

Evil eye and the kids tests use strict `>`. Jinn, magic and waswas use `>=` (`b.le` versus `b.lt` in the asm).

## 4. General test (`_resolveGeneralState` → `generateGeneralResult`)

The four category totals are mapped to a flag set `{evilEye, magic, jinn, waswas}`. The ordered rules below come from the asm, and the first match wins (E = evilEye, M = magic, J = jinn, W = waswas):

| # | Condition | Flags |
|---|---|---|
| 1 | M==192 && J==177 && E==97 && W==44 (intended "answered Yes to everything") | E M J W |
| 2 | all four == 0 | none |
| 3 | E≥90 && M≤100 && J≤100 && W≤20 | E |
| 4 | E≥70 && M≤90 && J≤90 && W≤20 | E |
| 5 | E≥70 && M≤90 && J≤90 && W≥25 | E W |
| 6 | E≥50 && M≤50 && J≥80 && W≤25 | E J |
| 7 | E≥25 && M≤40 && J≤40 && W≤20 | E |
| 8 | E≤40 && M≤80 && J≤80 && W≥20 | W |
| 9 | E≤50 && M≤80 && 80≤J≤120 && W≥20 | J W |
| 10 | M≥120 && J≥120 | M J |
| 11 | M≥110 && J<100 | M |
| 12 | M≥25 && J<20 | M |
| 13 | M≥25 && J≥25 | M J |
| 14 | M≥20 && J≥25 | **J** (not M J) |
| 15 | M≥20 | M |
| 16 | J≥20 | J |
| 17 | E≥20 | E |
| 18 | W≥20 | W |
| 19 | otherwise | none |

The HTML is the block for the resolved flag combination, followed by:
- the evil-eye ruqyah method, when `E && !J && !M`; with W, a variant that adds "also listen to audio #5";
- the "more about evil eye" link, when `E && !J && !M`;
- the blog and protection paragraph, always;
- the taweez note, when `M || J`.

The summary is the block's summary. The fallback summary is "সমস্যা (অনির্দিষ্ট) যাচাই সম্পন্ন হয়েছে".

**Quirks found:**
- **Rule 1 is stale.** With the shipped `allQuestion.json`, answering Yes to everything gives E=**102** (not 97), M=192, J=177, W=44. So the "all symptoms match" result never fires, and the user gets "M J" from rule 10 instead.
- **Dead branches.** The resolver can only produce 10 flag sets. The message blocks for E M, E M J, E M W, M W, M J W and E J W exist but are unreachable.
- **Rule 14** returns jinn only, even though magic is ≥20.

## 5. Result-link API (`DiagnosisApiService.submitAssessment`)

Called only when the user taps share.

```
POST https://test.ruqyahbd.org/api/result        (timeout 12 s)
Content-Type: application/json
X-App-Source: android_app
X-Platform: android

{"trackingId": "<uuid4>", "type": "<api type>", "appSource": "android_app",
 "platform": "android", "lang": "bn", "answers": ["হ্যাঁ", "না", ...]}
```
- `trackingId` is a random UUIDv4, created once and stored in SharedPreferences as `diagnosis_device_tracking_id`.
- `answers` holds the selected option texts in question order. Scores and question text aren't sent; the server recomputes from the answers.
- **200** with `success` and `id` gives the share link `https://test.ruqyahbd.org/bn/result?id=<id>`, saved via `DiagnosisHistoryService.updateShareUrl`.
- **429** gives "কিছুক্ষণ পর আবার চেষ্টা করুন…". Other failures give "সার্ভার থেকে ফলাফল লিংক তৈরি করা যায়নি।" or a network-error message.

`ruqyah_diagnosis.py` only builds this payload (`--payload`). It never sends it.

## 6. History (`DiagnosisHistoryService`)

Stored in `user.db`:
```sql
CREATE TABLE IF NOT EXISTS diagnosis_history (
  id TEXT PRIMARY KEY, date TEXT NOT NULL, problem TEXT,
  title TEXT NOT NULL DEFAULT '', summary TEXT NOT NULL DEFAULT '',
  details TEXT NOT NULL DEFAULT '', answers TEXT NOT NULL DEFAULT '[]', share_url TEXT);
CREATE INDEX IF NOT EXISTS idx_diagnosis_history_date ON diagnosis_history(date DESC);
```
- A save first deletes rows matching `id = ? OR (problem = ? AND summary = ?)`, so retaking a test with the same outcome replaces the old entry.
- The table is pruned to the newest **50** rows.
- Older versions kept history in SharedPreferences (`diagnosis_history_v1`), which is migrated on first access.

## Provenance and limits
- Thresholds and strings are extracted from the asm, not retyped. `tests/` asserts that every string literal in `diagnosis_result_generator.dart` is present in `rules/results.json`.
- The answer-to-API mapping closure was code-folded by the compiler. It was identified as `(a) => a.<field 0xc>`, which is the option text, from its other call sites rather than by disassembling it.
- The question text cleanup in `_clean()` and the result-screen UI layout weren't reproduced.
- The question data and result texts are the app publisher's content. Keep this extract for analysis and personal use.
