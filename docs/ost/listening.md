# Seat Swarm · OST v2 listening sheet / 配樂試聽記錄

**Status / 進度**
No Suno takes were supplied or generated. All 22 original Build 6 music recordings remain in place. The 66 rows in [takes.csv](takes.csv) reserve A, B and C for each cue. Empty fields mean no observation. The device and listening results below are pending.

尚未收到或生成 Suno 試作。第六版原有的 22 首配樂全部保留。[試作表](takes.csv) 為每首預留 A、B、C 三格，共 66 格。空白代表尚無觀察記錄。下列實機與試聽項目均待驗證。

## Choosing a take / 選曲

1. Use one cue, one language and the same Styles paragraph for all three instrumental takes. Give each a distinct Suno ID. Listen at matched volume.
   同一首曲子用同一語言、同一段 Styles 生成三個純器樂版本。分別記下 Suno 識別碼，調齊音量再試聽。
2. Compare each take with its cue page’s listening note. Record what you heard at the handoff, during the rest and across the loop. Reject vocals, erhu, filled rests, incorrect tempo or an incorrect edit length.
   對照每頁的「試聽重點」，寫下聲部交接、休止及循環接點的實際聽感。如有人聲、二胡、填滿空拍、速度不符或剪輯長度錯誤，即淘汰該版。
3. Measure the edited files. Duration must match bars × 180 ÷ BPM within 0.05 seconds. Target −23 LUFS ±1 and a true peak at or below −6 dBTP. A sting’s correlation with its lead must exceed 0.6. Confirm the entry against [melody.csv](melody.csv).
   量度剪輯後的檔案。秒數為小節數 × 180 ÷ BPM，容許誤差 0.05 秒。目標為 −23 LUFS ±1，真峰值不得高於 −6 dBTP。到站短句與主旋律的相關係數須大於 0.6。對照旋律表確認進場音型。
4. From the passing takes, keep the closest match to the listening note. Break ties by proximity to −23 LUFS and the melody table. Write the reason for each decision. Mark discarded takes as deleted only after their actual removal. If all fail, keep the installed file.
   合格版本中，以最符合試聽重點者優先。若難分高下，選較接近 −23 LUFS 和旋律表的版本。逐一說明取捨。實際移除後才標記已刪除。若全部未過關，保留現有配樂。

### Completing the register / 填寫試作表

Keep the cue numbers as two digits. Reserve the first three columns for the printed cue, take letter and target file. Use a working copy for incomplete auditions. The release check expects either a blank group or three complete records.

曲號保留兩位數。前三欄依次為曲號、版本代號與目標檔案。試聽途中請先填工作副本。正式檢查時，每組須保持空白或填齊三筆。

| Columns / 欄位 | Record / 填寫內容 |
| --- | --- |
| language, date, suno_id | `en` or `zh-Hant`, YYYY-MM-DD, unique take ID / 語言、日期、試作識別碼 |
| styles_sha256 | SHA-256 of the exact UTF-8 prompt without a final newline, identical for A/B/C / 三版共用的提示詞雜湊值，UTF-8 編碼，末尾不加換行 |
| listening_notes, screen | Listening evidence and `PASS` or `FAIL` / 聽感依據及篩選結果 |
| duration_s, bpm | Seconds and quarter-note tempo after editing / 剪輯後秒數與四分音符速度 |
| lufs, true_peak_dbtp, quote_corr | Measured values without units. Leave correlation blank except for stings / 只填數值，相關係數僅限到站短句 |
| decision, reason | `kept` or `deleted`, plus a specific reason / 保留或刪除並說明理由 |
| sha256 | SHA-256 of the edited file, captured before any deletion / 剪輯後檔案的雜湊值，刪除前記下 |

The kept row must match the delivered file and its [acceptance record](acceptance.csv). Run `python3 -B tools/ost/takes.py` to compare the files with the [Build 6 snapshot](../evidence/ost-v2/music-before.json). This check reads the log and audio. It never deletes a take. Keep the original snapshot intact.

保留版本須與交付檔及驗收表吻合。執行上列指令可比對第六版快照。檢查只讀取試作表與音檔，不會刪除試作。請保留原始快照。

## Listening tests / 試聽測試

These are human judgments. File measurements cannot complete the sheet. Record the revision, date, device, OS, output route and volume for each session. Use anonymous listener codes. Leave unanswered cells empty.

以下項目由真人判斷，不能用音檔量測結果代填。每次記錄版本、日期、裝置、系統、輸出方式及音量。試聽者使用代號，未作答的格子留空。

| Test / 項目 | Current status and reason / 進度與原因 | Date, setup, result and evidence / 日期、設備、結果與記錄 |
| --- | --- | --- |
| LT-1 | Not run. Five listeners were unavailable. / 尚未安排五人盲聽。 | |
| LT-2 | Not run. No on-device panel compared the candidate frown with rewards. / 尚無實機試聽小組比較皺眉候選音效及獎勵音。 | |
| LT-3 | Not run. No physical phone and headphones were connected. / 未連接實機與耳機。 | |
| LT-4 | Not run. No iPhone speaker was available. / 無實機揚聲器可供試聽。 | |
| LT-5 | Not run. No physical device was available for interruptions or switch tests. / 無實機可測來電中斷或靜音開關。 | |
| LT-6 | Not run. No independent Traditional Chinese reader reviewed the final text. / 尚未由獨立繁體中文讀者審閱定稿。 | |

### LT-1 · Blind listening / 盲聽

Hide the book and filenames. Play each venue’s bed with its lead, then the sting. Vary the order between listeners. Include both endings. Ask which place the instruments suggest, which phrase came back and how the pacing felt. Record the listener’s own words before scoring.

藏起曲本及檔名。每個場景先合播伴奏與主旋律，再播到站短句。每位聽者的播放順序不同，並包括兩個結局。詢問樂器讓人想到哪裡、哪句旋律再次出現，以及對節奏的感受。先記下原話，再評分。

Each venue needs at least 4/5 correct identifications by instrument. At least 4/5 must hear the window tune return and at least 4/5 must describe a calm or cozy experience. No one may describe tension or pressure.

每個場景至少四人能憑樂器辨認。至少四人聽出窗邊旋律再次出現，至少四人覺得平靜或溫馨，沒有人覺得緊張或受到催促。

| ID | Bus / 巴士 | Café / 咖啡館 | Theater / 電影院 | Wedding / 婚禮 | Ferry / 渡輪 | Concert / 音樂會 | Return heard / 聽出再現 | Listener’s words / 原話 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | | | | | | | | |
| B | | | | | | | | |
| C | | | | | | | | |
| D | | | | | | | | |
| E | | | | | | | | |

### LT-2 · Frown and reward / 皺眉與獎勵

Use actual playback gains on a device. Compare a worsening swap, a chain, and a chain under a rider call. Test every chain length. Listen for the wooden B3 G3 descent, a clear reward and an audible stamp. No listener should hear the frown as louder than any chain. At least 4/5 must find the frown gentle and the chain rewarding. A device decision is required before shipping a new frown.

以實機播放音量比較讓乘客不滿的換位、連鎖反應，以及乘客叫聲下的連鎖反應。逐一測試各種連鎖長度。留意木質音色的 B3 G3 下行、獎勵音與蓋章聲。沒有人覺得皺眉聲比任何連鎖音更響，且至少四人覺得皺眉聲溫和、連鎖音像獎勵，才算合格。皺眉聲改版須經實機判斷才可發行。

| ID | Candidate / 版本 | Any louder frown / 皺眉較響 | Gentle / 溫和 | Rewarding / 有獎勵感 | Notes on masking or stamp / 遮蔽或蓋章聲 |
| --- | --- | --- | --- | --- | --- |
| A | | | | | |
| B | | | | | |
| C | | | | | |
| D | | | | | |
| E | | | | | |

### LT-3 to LT-6 · Device and language checks / 實機與文字覆核

- **LT-3** Play two full loops per venue over AirPods or wired headphones. Require clean joins, audible ducking without a dropout, and clear calls, stamps and chains. / 以 AirPods 或有線耳機聽每個場景完整循環兩遍。接點無雜聲，配樂壓低時不中斷，叫聲、蓋章及連鎖音清楚。
- **LT-4** Repeat LT-3 on the iPhone speaker at 50% volume. Confirm both the stamp and sign chimes cut through the bed. / 以 iPhone 揚聲器在 50% 音量重做 LT-3，確認蓋章和標誌提示音都能穿過伴奏。
- **LT-5** Compare silent switch, interruptions, background and return, and separate music and sound toggles against Build 6. / 對照第六版測試靜音開關、中斷、切到背景再返回，以及音樂與音效的獨立開關。
- **LT-6** Have a Traditional Chinese reader compare all 22 pairs. Record any unnatural wording, wrong pitch order, missing rest or incorrect instrument handoff by cue number. / 請繁體中文讀者逐一比對 22 組提示詞，按曲號記下不自然的用語、音序錯誤、漏掉的休止或聲部交接錯誤。
