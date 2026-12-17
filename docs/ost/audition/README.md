# D38 · A softer response / 輕一點的皺眉聲

**For listening only. LT-2 is open.** [Candidate A](hmm.wav) is a lossless 24 kHz mono master for an alternate version of the wooden B3 G3 frown. The installed Build 6 file is unchanged. Record device listening on [the LT-2 sheet](../listening.md#lt-2--frown-and-reward--皺眉與獎勵).

**僅供試聽，LT-2 尚未進行。** A 版保留 B3 G3 的木質下行音色，試聽母帶為 24 kHz 單聲道無損檔。第六版原來的音效維持不變。請在試聽表記錄實機結果。

## What changed / 三種方案

| Trial / 版本 | File RMS · dBFS | Modeled playback RMS · dBFS | Decision / 選擇 |
| --- | ---: | ---: | --- |
| Build 6 | −15.727 | −15.727 | Current reference / 現行版本 |
| A | −28.123 | −28.123 | Selected for LT-2. One generator constant changes. Timing stays intact. / 只改生成音量，保留節奏，送交試聽。 |
| B | −15.727 | −28.123 | Reverted. A 0.24 player gain leaves the file above the limit. / 播放時才降低音量，原檔仍超標，已撤回。 |
| C | −28.543 | −28.543 | Reverted. Shortening each note to 130 ms also changes its release. / 每音縮至 130 毫秒，尾音也改變，已撤回。 |

FFmpeg measured the complete PCM files. Multiplying samples by the software gain predicts the playback level before any mixing. B is a Swift source trial with an offline gain calculation. It was not run on an iPhone. A reduces the generator’s peak sample from 11200 to 2688 and leaves the 117 ms spacing and 281 ms clip length intact. It matches the original scaled by 0.24 to within one integer sample unit.

FFmpeg 量測整段 PCM。表中的播放值按軟體增益推算，未計混音與硬體。B 版只檢查 Swift 修改並在離線環境換算音量，未經實機測試。A 版將生成峰值由 11200 降至 2688，兩音起點仍相隔 117 毫秒，總長仍是 281 毫秒。與原檔乘以 0.24 相比，每個取樣值相差不到一個整數單位。

The chain3 file measured −25.294 dBFS RMS and the stamp measured −31.527. At ordinary gain 0.8 the chain3 estimate is −27.233. During rider calls the 0.38 setting puts that estimate at −33.699. Compare transitions in both directions, including a frown immediately before and after a chain. The file-level pass does not establish audibility.

三連鎖原檔的均方根為 −25.294 dBFS，蓋章音為 −31.527。三連鎖平常增益為 0.8，推算值為 −27.233。乘客發聲時減至 0.38，推算值為 −33.699。請比較皺眉聲接著連鎖音，以及連鎖音接著皺眉聲的情況。檔案音量合格後，仍須確認實際聽感。

## Verify the experiment / 重現試驗

Run `python3 -B tools/ost/frown.py` from the project root. It applies the three source patches in temporary directories, renders PCM, checks pitches and measurements, and reconstructs Git object IDs from [local study records](../../evidence/ost-v2/frown/native.json). [Full readings](../../evidence/ost-v2/frown/variants.csv) include file hashes. No app files are written.

在專案根目錄執行上列指令，即可在臨時資料夾重做三個版本、核對音高與量測值，並重建試驗提交的識別碼。程式不會寫入遊戲目錄。

The temporary Git clone used local commit `d13e58f`, whose tree `d0ea05d57a5f611fd9d44752b4f77a7597346e80` matches [Build 6](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/b676fbc9170cbd27f4afbfd020b432d3fbcfe3cb). Reverting B and C restored that tree before each temporary branch was deleted. These IDs belong to the experiment only.

臨時 Git 工作區以第六版相同的檔案樹為起點。B 與 C 先撤回修改、確認檔案樹還原，再刪除試驗分支。以下識別碼只屬於本次離線試驗。

| Trial | Local candidate | Local removal commit |
| --- | --- | --- |
| [A](A.patch) | `fee5ecab69ac30cef8f7a90e9404317e6d2605c0` | Retained as an audition master / 保留為試聽母帶 |
| [B](../../evidence/ost-v2/frown/B.patch) | `7a29f94dadd4fc2b73fc332051b5738edc291fbf` | `d0123f6be8510a0f05f1dbb9cb3f9908bd910f83` |
| [C](../../evidence/ost-v2/frown/C.patch) | `d8c5fda98c3ffb718429965eda26d8cbb3fe9e61` | `7308b2673dfdfdb0270c3eab2f5b5d2087f9bb94` |
