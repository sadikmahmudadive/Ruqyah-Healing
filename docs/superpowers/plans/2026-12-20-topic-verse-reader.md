# Topic-Based Verse Reader: Comparison and Plan

**Goal:** Let users read and listen to ruqyah verses grouped by topic (evil eye, sihr, sakinah, rizq…), extending the Daily Ruqyah Guide that now ships with 7 topics.

**Status:** Phase 1 is built (the Daily Ruqyah Guide). Phase 2 is built: Shifa, Sakinah, Provision and Family are fetched once and kept offline. Phase 3 is built. Phase 4 is built and deployed (Firestore rules, admin API, admin website).

## 1. ruqya.guide topics vs the app

ruqya.guide has 16 topics. The app currently holds 50 Quran ayahs and 10 prophetic duas (`RuqyahApiService._registerDefaultData`).

| ruqya.guide topic (verse count) | In the app | Gap |
|---|---|---|
| 001 Everything (61) | Complete Ruqyah, Emergency | Mostly covered: Fatihah, 2:1-5, 163-164, 255, 285-286, Quls |
| 002 Evil Eye (288) | Evil Eye & Envy | Has 68:51-52 + Quls; lacks e.g. 67:3-4, 12:67 |
| 003 Black Magic (233) | Sihr (Magic) | Has 2:102, 7:117-120, 10:81-82, 20:69; lacks 20:65-70 range |
| 012 Tranquility & Healing (95) | Illness & Pain (duas only) | **No shifa verses** (9:14, 10:57, 16:69, 17:82, 26:80, 41:44) and **no sakinah verses** (2:248, 9:26, 9:40, 48:4, 48:18, 48:26) |
| 013 Injustice & Oppression (94) | Distress & Relief (21:87, 9:129) | Thin |
| 014 Flying-type Jinn (30) / 016 Possessive-type (781) | Jinn & Waswas | Has 37:1-2,7, 59:21, 72:1, 23:115-116; no split by type |
| 004 Blessings, 005 Provisions, 006 Blockages, 007 Marriage & Wombs, 008 Condemning Immorality, 009 Knowledge & Wisdom, 010 Revival, 011 Charitability, 015 Worship | — | **Not covered** |

The app has things ruqya.guide lacks: transliteration, prophetic duas with hadith references, a "how to use" step list, and verse-synced audio with offline download.

**Licensing:** ruqya.guide states no licence. Its curation (which verses go in which topic) and its translation text should not be copied without the operators' permission. The plan builds topics from standard, widely cited ruqyah verses, and takes text from the source the app already uses (alquran.cloud: Uthmani text, Saheeh International, Alafasy audio).

## 2. Phase 1 (done): Daily Ruqyah Guide

- `lib/data/daily_ruqyah_guide.dart`: `RuqyahGuideTopic {id, title, arabicTitle, summary, refs}` and `kDailyRuqyahGuide` (7 topics). `toContent()` resolves refs through `RuqyahApiService.findByRef`.
- `lib/screens/daily_ruqyah_guide_screen.dart`: a "How to use" card plus topic cards. A tap opens `FullAudioPlayerScreen(customContent:, autoplay: false)`, which already acts as the reader (Arabic, transliteration and meaning toggles, verse-synced audio).
- Ruqyah Hub: "PDF Guides" is now "Guides". The card shows "7 topics • Read & listen" and opens the guide; the fake download toast is gone.
- Tests: `test/daily_ruqyah_guide_test.dart` (7), plus a stress entry in `ui_robustness_test.dart`.

## 3. Phase 2: topics beyond the local catalogue

**Done (2026-12-21): Shifa and Sakinah.**
- `RuqyahApiService.resolveRefs(refs, {client})` returns verses in order: the app's own catalogue first, then verses saved on the phone (SharedPreferences `ruqyah_fetched_ayahs_v1`), then alquran.cloud (each fetched verse is saved). Anything still missing throws `MissingVersesException(refs)`.
- `RuqyahGuideTopic.load({client})` replaces `toContent()`; `isReady`, `countLabel` and `trackId` are getters.
- New topics: **Healing Verses (Shifa)** 9:14, 10:57, 16:69, 17:82, 26:80, 41:44, and **Tranquility (Sakinah)** 2:248, 9:26, 9:40, 48:4, 48:18, 48:26. All 12 checked against the live API.
- Guide screen: a spinner on the topic while it loads. Offline on first open, a toast says to connect once; tapping again retries.
- Tests: 4 for `resolveRefs` (local only, fetch only what's missing, offline after saving, offline and never fetched), plus Sakinah fetch-and-open and Shifa offline.

**Done (2026-12-21): Provision & Ease** (65:2-3, 94:5-6, 71:10-12) and **Family & Children** (25:74, 3:38, 21:89). Data-only; all 10 verses checked against the live API. Phase 2 is complete: the guide has 11 topics.

## 4. Phase 3: reader polish (done 2026-12-21)

- **Arabic font:** Amiri Quran (SIL OFL 1.1) is bundled at `assets/fonts/AmiriQuran-Regular.ttf`, with its licence beside it and registered in `main.dart` for the licences page. The reader's Arabic uses it at regular weight (it has one weight).
- **Arabic text size:** Small / Medium / Large / X-Large (×0.85, ×1, ×1.2, ×1.4) in the player's More sheet, saved as `recitation_arabic_scale`.
- **Repeat each verse:** Once / 3× / 7× in the More sheet (`RecitationPlayerController.setRepeatEach`). When a verse ends naturally with repeats left, the controller seeks back to its start. Any jump the user makes (tap a verse, next, previous, skip, scrub) starts that verse's count afresh. The last verse repeats too. Not saved between sessions.
- **Bookmarks:** a bookmark button on each verse (`VerseBookmarks`, prefs `bookmarked_verses`). When there are any, the Daily Ruqyah Guide shows a "Bookmarked verses" card that opens them in the reader.
- **Also fixed:** the More sheet's choice chips stretched to full width; they are now sized to their labels.
- Tests: `test/verse_reader_test.dart` (5 repeat-logic tests on the controller, 7 widget tests).

**Known limit:** on a device, a repeat may let the first instant of the next verse play before the seek back lands, because just_audio moves on by itself. If that is audible, the fix is to use `LoopMode.one` and count loops instead.

## 5. Phase 4: manage topics from the admin site (built and deployed 2026-12-21)

- **Firestore** `ruqyah_topics/{topic_id}`: `title`, `arabic_title`, `summary`, `refs[]`, `order`, `published`. Rules: anyone reads, admins write (tested in the emulator, 9 cases).
- **Merge, not replace:** the app shows its 11 built-in topics (at order 10, 20 … 110) with the documents laid over them. A new id adds a topic at its `order`, or last. A built-in id replaces that topic. `published: false` hides it. With no documents, or no connection, the guide is exactly the built-in one. (`mergeGuideTopics`, `RuqyahTopicSource`.)
- **The app skips** any ref it can't open, and any published document without a title or a usable verse.
- **Admin API** resource `ruqyah-topics`: every ref must be a real verse (surah 1–114, ayah within that surah's count) or one of the app's 8 duas; at least one is required. The topic-id help lists the built-in ids.
- **Web dashboard:** "Ruqyah guide" under Content; the editor is drawn from the API definition.
- **In-app admin:** "Ruqyah guide" resource (adds topics; ids are automatic, so changing a built-in is done on the web). New documents start published: the old hard-coded `active` default became a per-field `startsOn` flag.
- **Drift guard:** a Flutter test reads `admin/api/src/resources/ruqyah-refs.ts` and checks its dua list and built-in ids match the app.

## Known issues found along the way

- ~~The custom dua audio URLs (`everyayah.com/data/quran_dua/dua_*.mp3`) return 404.~~ Fixed 2026-12-21: six duas now stream from Hisn al-Muslim (`hisnmuslim.com/audio/ar/<id>.mp3`: Muslim 2202 → 243, Abi Dawood 5088 → 86, Muslim 2708 → 216, Tirmidhi 2083 → 148, Bukhari 6345 → 122, Bukhari 3371 → 146), matched by Arabic text. The evil-eye dua now shows the hadith's own wording ("U'īdhukumā", said over Hasan and Husayn) so it matches its recording. That recording opens with a chapter title and the narrator's line, so the app starts it at 12.7 s (`Ayah.audioStart`). Two others open with a title and start after it: 216 at 7.1 s, 122 at 5.5 s. 243 has spoken instructions between the words of the dua, so only 8.86-9.85 s (3 times) and 13.75-19.8 s (7 times) are played, as one item (`Ayah.audioParts`) that "repeat each verse" leaves alone (`Ayah.hasOwnRepeats`). 148 (0.7-6.1 s, 7 times) and 86 (0.3-9.1 s, 3 times) are done the same way, without the spoken "seven times" and "three times". The site offers an API for developers but states no licence, so the app streams from it and does not re-host. Jibril's dua (Muslim 2186) and the healing dua (Bukhari 5743) aren't in Hisn al-Muslim, so those two are read-along: a timed pause (`Ayah.readAlongTime`) clipped from a bundled 45 s silent file, `assets/audio/silence_45s.mp3`. (Not `SilenceAudioSource`: its message to the player drops the MediaItem tag, and just_audio_background asserts on that.) with a "Read along · no recording" label.
- The Ruqyah Hub topic chips (Protection, Evil Eye, Sihr, "Wasvas") only change selection and filter nothing. "Wasvas" is a typo for "Waswas". They could filter or deep-link into the guide topics.
