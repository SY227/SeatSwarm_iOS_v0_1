"""Print the score appendices from the same route and file records as the checkers."""
from book import *
from html import escape as esc
from types import SimpleNamespace

after=read_rows('acceptance.csv')
with (archive/'acceptance-before.csv').open(encoding='utf-8',newline='') as f:before=list(csv.DictReader(f))
audio={x['file']:x for x in after}
old={x['file']:x for x in before}
groups=json.loads((here/'routes.json').read_text())
headings=[('When a rider speaks','乘客開口時','MIX / 混音'),
          ('Follow the journey','從開場到歸途','ROUTING / 音樂路由'),
          ('What each move sounds like','動作、環境與乘客聲音','ROUTING / 音效路由'),
          ('The 22 music files','配樂檔案驗收','ACCEPTANCE / 音樂'),
          ('Rooms and riders','環境音與乘客語音驗收','ACCEPTANCE / 場景'),
          ('Hands, signs and reactions','操作聲、情緒與備用檔案驗收','ACCEPTANCE / 回饋'),
          ('How busy is the room?','從演奏聲部判斷動感','ENERGY / 動感分級'),
          ('Choose the take','選曲與試聽紀錄','LISTENING / 試聽')]
def dec(n):return f'{float(n):.1f}'.replace('-','−')
def rms(pattern):
    if pattern.startswith('*'):
        values=[float(r['rms_dbfs']) for r in after if r['role']==pattern[1:]]
        return dec(min(values))+'…'+dec(max(values))
    return ' / '.join(dec(audio[f]['rms_dbfs']) for f in pattern.split())
mix=[
 ('Bus bed · 伴奏','Drive/base-bus.m4a','Power balance','Reference','基準'),
 ('Bus lead · 主奏','Drive/color-bus.m4a','0.42 / 0.61 / 0.28','Rotate by lap','每圈輪替'),
 ('Joy · 安心','Drive/joy.m4a','0.48 × share','Follow comfort','依滿意比例'),
 ('Bus sting · 短句','Drive/sting-bus.m4a','0.18 / 0.52','Intro / last 1.2 s','開場／尾段'),
 ('Frown A · 皺眉','Six/hmm.wav','1.0','B3 G3 · audition','只供試聽'),
 ('Chains · 連鎖','*Chain','0.8 / 0.38','Lower under calls','叫聲時降低'),
 ('Stamp · 蓋章','stamp.wav','0.82','Ticket fills','車票蓋章'),
 ('Sign · 心願','ruleTick.wav ruleChord.wav','0.82','Tick / chord','單音／和弦'),
 ('All happy · 滿意','happy.wav','0.82','Once on entry','進入狀態一次'),
 ('Lift / land · 拖放','lift.wav land.wav','0.82','Hands on / off','提起／落座'),
 ('Atmosphere · 環境','*Ambience','1.0 × duck','−36…−32 LUFS','環境目標'),
 ('World · 景物','*World','0.82 × duck','View, sound, scent','景色、聲音、氣味')]
levels=[
 ('1  still','Sparse solo. Leave a whole bar for the reply.','獨奏疏落，讓出整小節。'),
 ('2  light','A lead and one pulse or answering part.','主奏加一個拍點或答句聲部。'),
 ('3  moving','Three or four parts with colour and no steady drum.','三至四部，加入音色，沒有固定鼓點。'),
 ('4  dancing','Three or four parts with a repeated brush or drum.','三至四部，有規律的鼓刷或鼓點。'),
 ('5  full','Four players, drum and the widest register.','四位樂手，有鼓，音域最寬。')]
trials=[
 ('LT-1','Blind listening','Play the six pairs, stings and two endings. At least four of five listeners identify each venue, recognize the theme and find it calm. Nobody feels rushed.',
  '盲聽六組場景、短句與兩個結局。五人中至少四人認得各場景、聽出主題再現並感到放鬆，沒有人覺得被催促。'),
 ('LT-2','Frown and chain','Compare the original, A and chain3 on a phone, also during a call from a rider. The frown must never sound louder. Four of five should find it gentle and the chain rewarding.',
  '用手機比較原版、A 版和三人連鎖，也要加入乘客叫聲。皺眉聲不可更響。至少四人覺得它輕柔，連鎖像獎勵。'),
 ('LT-3','Headphones','Hear two full loops per venue. Check seams, ducking, calls, stamps and chains.',
  '每個場景戴耳機聽兩輪。檢查接縫、音量讓位、叫聲、蓋章及連鎖。'),
 ('LT-4','Phone speaker','Repeat at 50% volume. Check the ticket stamp and single sign over the bed.',
  '手機外放音量調到 50%，再聽蓋章和單音提示是否清楚。'),
 ('LT-5','System audio','Check silent mode, interruption, background return and both audio toggles.',
  '測試靜音、中斷、返回前景，以及音樂和音效兩個開關。'),
 ('LT-6','Language','Ask a Traditional Chinese reader to check phrasing, pitch order and rests.',
  '請繁中讀者核對行文、音序和休止拍數，確認讀來自然。')]
def small(en,zh,kind='intro2'):
    return f'<div class="{kind}"><div>{esc(en)}</div><div class="tc" lang="zh-Hant">{esc(zh)}</div></div>'
def addenda(mkpage,table,h):
    result=[]
    def page(num,kind,inside,foot):
        en,zh,head=headings[num-28]
        result.append(mkpage(num,'append '+kind,head,h(en,zh,'OST v2 &nbsp; / &nbsp; '+foot)+inside,foot))
    content=small('Measured channel 1 or mono RMS in dBFS. Gains come from the player. Calls, stamps and the all-happy cue lower the music and ambience by −6 dB. Limit playback to 2 cues with a 46 ms attack.',
                  '檔案以第一聲道或單聲道量度 RMS，單位為 dBFS。增益取自播放器。乘客叫聲、蓋章類及全員滿意音效讓音樂和環境聲降低 6 dB。最多同時播放兩個音效，起效時間 46 毫秒。')
    content+=table('mixgrid',['SOUND / 聲音','RMS · dBFS','GAIN / 增益','ACTION / 用途'],[[x,rms(y),g,f'{a} · {z}'] for x,y,g,a,z in mix])
    content+='<h3>Make the frown quieter <span>讓皺眉聲輕一點</span></h3>'
    content+=small('Installed hmm.wav measures −15.7 dBFS, 9.6 dB above chain3 at −25.3. The staged edit measures −28.1. Keep the frown at or below chain3. During rider calls, chain gain falls to 0.38. Check for masking on a phone before replacing anything.',
            '原版皺眉聲為 −15.7 dBFS，比三人連鎖的 −25.3 高 9.6 dB。試聽版為 −28.1。皺眉聲不可比連鎖更響。乘客叫聲會把連鎖增益壓到 0.38，換檔前要用手機檢查是否被蓋過。','note2')
    content+='<h3>Priority <span>聲音優先順序</span></h3>'
    content+=small('Build 6 ties frown, stamp, signs and chains at the top. They can displace lower voices. Next come the happy cue, calls, world and foley. A 0.18 gain blends the bus sting over the opening. A 0.52 gain plays the settlement tail.',
                   '第六版把皺眉、蓋章、心願和連鎖並列最高，可中斷低順位音效。接著是全員滿意、乘客叫聲、景物和動作音。0.18 用於開場疊上巴士短句，0.52 用於全員坐好時的尾段。','note2')
    content+=small('Proposed priority · Frown and stamp → chains → rider calls → all happy → world → ambience → music. Preserve the chain when a frown overlaps it.',
                   '建議順序：皺眉與蓋章 → 連鎖 → 乘客叫聲 → 全員滿意 → 景物 → 環境 → 音樂。兩者相遇時，連鎖仍要清楚。','tint2')
    page(28,'mix',content,'D38 &nbsp; / &nbsp; MEASURED FILES AND PLAYBACK')
    for side in (0,1):
        content=small(*([('Read paths from app/Assets/Sound/. Start each venue’s bed, lead and joy together. The offset is for a first visit. A return uses the saved playhead.',
                          '以下路徑由 app/Assets/Sound/ 開始。伴奏、主旋律與安心聲部對齊播放。初訪從表列時間開始，再訪接續上次的位置。'),
                         ('Each brace expands to the listed names. The game schedules these sounds separately. Keep the original calls and environmental sounds out of the Suno prompts.',
                          '大括號依列出的檔名展開。各聲音由遊戲分開觸發。乘客叫聲和環境聲都留在配樂提示詞之外。')][side]))
        for group in groups[side*2:side*2+2]:
            content+='<h3>'+group['title']+'<span>'+group['zh']+'</span></h3><div class="rgrid rh"><div>TRIGGER / 觸發</div><div>FILES / 檔案</div><div>PLAY / 起點</div></div>'
            for r in group['rows']:
                content+=f"""<div class="rgrid"><div>{esc(r['en'])}<div class="cmini">{esc(r['zh'])}</div></div><div class="path">{esc(r['files'])}</div><div>{esc(r['play'])}</div></div>"""
        if side==0:
            content+=small('The opening postcard layers the bus sting over the title. Crossings play the next venue’s sting once. Settlement reuses its last 1.2 seconds. Daily Seat adds no sound of its own. The stamp belongs to the completion ticket, never the album.',
                           '開場在標題曲上疊巴士短句。過場只播一次下一站的短句，坐好時重用最後 1.2 秒。每日座位沒有額外音效。蓋章聲屬於完成車票，貼紙簿保持安靜。','tint2')
        else:
            content+=small('Venue names · bus, cafe, theater, wedding, ferry, concert. Rider names · cat, owl, parrot, skunk, bunny, duckling, parentDuck, dog. Each bank holds four moods with four takes each. The eight banks contain 128 distinct clips.',
                           '六個場景代號與八位乘客的檔名如上。每個語音庫分四種情緒，每種四段，八個語音庫共 128 段。單音提示會響，多音和弦已載入備用。','tint2')
        page(29+side,'route',content,'D40 &nbsp; / &nbsp; AUDIO ROUTES '+str(side+1)+' OF 2')
    music=[r for r in after if r['cue']]
    rooms=[r for r in after if r['role'] in ['World','Ambience','Calls']]
    rest=[r for r in after if r not in rooms and r not in music]
    assert list(map(len,[music,rooms,rest]))==[22,23,26]
    def cut(r):
        p=r['file']
        if p=='Six/hmm.wav':return 'hmm.wav · A'
        return Path(p).name
    for idx,rows in enumerate([music,rooms,rest]):
        if idx==0:
            content=small('All 22 installed cues passed the file checks. Printed seconds are decoded lengths. All files use stereo AAC at 32 kHz. The target is 64 kbps, −23 ±1 LUFS and a true peak no higher than −6 dBTP.',
                        '現有 22 首配樂全部通過檔案檢查。秒數為解碼長度，格式為 32 kHz 雙聲道 AAC。目標 64 kbps、−23 ±1 LUFS，真峰值不超過 −6 dBTP。')
        elif idx==1:
            content=small('The eight call banks are measured as consecutive audio clips. Each row excludes the binary length headers. World cues use the Drive folder. The six ambience beds use the Sound folder.',
                        '八個乘客語音庫按片段順序解碼，略過標示長度的資料。景物音放在 Drive 資料夾，六條環境音放在 Sound 資料夾。')
        else:
            content=small('The table uses the review WAV for A. The shipped frown still fails the file-level rule. A dash indicates a clip shorter than one complete loudness block.',
                        '表內 A 代表試聽版 WAV。現有皺眉聲仍未通過音量要求。短於一個完整響度分析區塊的片段以橫線表示。')
        if idx==0:
            hdr=['NO.','FILE / 檔案','ROLE','SEC','kbps','LUFS','dBTP','END / r','TEST']
            def vals(r):return [r['cue'],cut(r),r['role'],f"{float(r['duration_s']):.3f}",f"{int(r['bitrate'])/1000:.1f}",dec(r['lufs']),dec(r['true_peak_dbtp']),r['quote_corr'] or 'Clear',r['result']]
            endpair=('Clear means the final 3 ms measure at or below −45 dBFS in the mono probe, a proposed threshold. No loop has a fully silent last bar. For stings, r is the correlation with the installed lead. All six exceed 0.6. The new prompts set edit targets.',
                     'Clear 依建議門檻判定，單聲道末 3 毫秒不高於 −45 dBFS。現有循環的末小節都不是全休。短句欄列出與主奏的相關係數，六首皆高於 0.6。新提示詞描述剪輯目標。')
        else:
            hdr=['FILE / 檔案','ROLE','SEC','kHz','CH','RMS','LUFS','dBTP','TEST']
            def vals(r):return [cut(r),r['role'],f"{float(r['duration_s']):.3f}",f"{int(r['sample_rate'])/1000:g}",r['channels'],dec(r['rms_dbfs']),dec(r['lufs']) if r['lufs']!='N/A' else '—',dec(r['true_peak_dbtp']),r['result']]
            endpair=[None,('For ambience, test −36 to −32 LUFS. RMS is channel 1 or mono. See acceptance.csv for exact paths, codecs, bitrates and SHA-256 digests.',
                           '環境音標準為 −36 至 −32 LUFS。RMS 取第一聲道或單聲道。完整路徑、編碼、位元率和雜湊值見 acceptance.csv。'),
                     ('Installed audio passed 70 of 71 rows. The review set with A passed all 71. The two legacy tracks remain unused. A device comparison is still required.',
                      '現有檔案 71 項中通過 70 項。換入試聽版 A 後通過 71 項。兩首舊曲未啟用，仍須實機比較。')][idx]
        content+=table('meter '+('musicrows' if idx==0 else 'fxrows'),hdr,[vals(r) for r in rows])+small(*endpair,'tint2')
        page(31+idx,'accept',content,f'D39 &nbsp; / &nbsp; {len(rows)} FILES &nbsp; / &nbsp; {idx+1} OF 3')
    content=small('Proposed scoring rule for the arrangements. Count distinct players used across a cue, including a handoff. A single piano counts once. Apply the highest matching level. The level describes the requested performance, not file volume.',
                  '建議分級以整首曲子用到的演奏者計算，交接也算在內。鋼琴雙手仍算一人。符合多項時採最高級。分級描述編曲，與檔案響度分開。')
    content+=table('criteria',['LEVEL','ARRANGEMENT','演奏方式'],levels)
    content+=table('meter counts',['NO.','LV','PARTS','PLAYERS / 演奏聲部'],[[c['id'],str(c['e']),str(len(c['parts'])),' + '.join(c['parts'])] for c in cues])
    content+=small('For the concert, count the bass and drum once when combining the parts. Keep the shared pulse in the bed export and isolate the bells and piano in the lead.',
                    '音樂會合軌時，低音和鼓只留一份。共同拍點放在伴奏，主旋律分軌只保留玻璃鈴和電鋼琴。','tint2')
    page(34,'parts',content,'D41 &nbsp; / &nbsp; ENERGY BY ARRANGEMENT')
    content=small('The 66 slots in takes.csv are blank. No Suno take has been generated, selected or deleted. The installed recordings are the references. All six listening checks are pending.',
              '試作表的 66 格均留空。目前沒有生成、選用或刪除 Suno 試作。現有錄音用作參考，以下六項均待試聽。')
    content+='<h3>One prompt, three takes<span>同一段提示詞，三次試作</span></h3>'
    content+=small('Use the same language for A, B and C. Reject voices, erhu, extra fills, incorrect length or tempo. Measure each edit. Among the passing versions keep the closest match to the listening note. Break ties by proximity to −23 LUFS and the written tune. Record both rejected takes and reasons before deletion.',
                   'A、B、C 使用同一語言。人聲、二胡、多餘過門、長度或速度錯誤都淘汰。逐一量度剪輯成品。合格者之中選最符合試聽重點的版本。若平手，看哪個更接近 −23 LUFS 和原譜。刪除前記下其餘兩版和原因。','tint2')
    for key,what,english,chinese in trials:
        content+='<div class="trial"><b>'+key+'</b><div><strong>'+what+'</strong>'+small(english,chinese,'testwords')+'</div></div>'
    content+=small('Record judgments in docs/ost/listening.md. Do not install A until LT-2 passes.','結果記在 docs/ost/listening.md。LT-2 通過後才可換入 A 版。','note2')
    page(35,'takes',content,'D39 &nbsp; / &nbsp; LT-1 TO LT-6')
    return result
