import json,math
from pathlib import Path
here=Path(__file__).resolve().parent
import csv
root=here.parents[1]
docs=root/'docs/ost'
assets=root/'app/Assets'
archive=root/'docs/evidence/ost-v2'
dist=root/'dist'
dist.mkdir(exist_ok=True)
chapters={
'opening':('The long way there','啟程','PROLOGUE','TITLE / MAP','Story/Menu.jpg','Story/Menu.jpg','Story/Menu.jpg'),
'bus':('Countryside bus','鄉間巴士','01','01–08','Venues/bus.jpg','Story/Dawn.jpg','Story/Menu.jpg'),
'cafe':('Harborside café','海港咖啡館','02','09–16','Venues/cafe.jpg','Story/Stop0.jpg','Story/Stop0.jpg'),
'theater':('Movie theater','電影院','03','17–24','Venues/theater.jpg','Story/Stop1.jpg','Story/Stop1.jpg'),
'wedding':('Garden wedding','花園婚禮','04','25–32','Venues/wedding.jpg','Story/Stop2.jpg','Story/Stop2.jpg'),
'ferry':('Evening ferry','暮色渡輪','05','33–40','Venues/ferry.jpg','Story/Stop3.jpg','Story/Stop3.jpg'),
'concert':('Lantern concert','燈會音樂會','06','41–48','Venues/concert.jpg','Story/Night.jpg','Story/Night.jpg'),
'joy':('Every room','每個場景','ALL','01–48 / DAILY','Story/Map.jpg','Story/Map.jpg','Story/Map.jpg'),
'lanternNight':('Lantern Night','燈火之夜','ENDING A','100–144','Story/Night.jpg','Story/Night.jpg','Story/Night.jpg'),
'quietRideHome':('Quiet Ride Home','靜靜回家','ENDING B','0–99','Story/Quiet.jpg','Story/Quiet.jpg','Story/Quiet.jpg')}
title='Seat Swarm'
subtitle='A Seat in the Song'
ctitle='歌裡留個位'
premise='Duckling’s three notes pass from seat to seat until Mum can hear the answer from two seats away.'
cpremise='小鴨的三個音在座位間傳來傳去，最後，隔了兩個座位的媽媽也聽見了答句。'
goal='With eyes closed, the player should hear the instant one rider makes room for another.'
cgoal='即使閉上眼睛，也要聽得出誰在那一刻挪了挪身子，給朋友讓了個位。'
direction=[
 ('The window tune','窗邊的旋律',
 'Call A4 C#5 E5 on beat 1, the “and” of 2 and beat 3. Answer B4 A4 on beats 1 and 3 of the next bar. Let F#4 sit alone in bar 3. The lead rests in bar 4.',
 '第 1 拍、第 2 拍後半拍及第 3 拍唱出 A4 C#5 E5。下小節第 1、3 拍答 B4 A4。第 3 小節只留 F#4，第 4 小節主奏休息。'),
 ('One seat, one voice','一個座位，一個聲音',
 'Give the bus felt piano and the café electric piano. Switch to horn for the theater, violin for the wedding, flute for the ferry and glass for the concert. Use a music box at the title and solo piano going home.',
 '巴士用毛氈鋼琴，咖啡館換電鋼琴。到了電影院就收起琴鍵，改用弱音法國號。婚禮用小提琴，渡輪用長笛，音樂會用玻璃鈴。音樂盒只在標題出現，歸途只留一架鋼琴。'),
 ('Keep the floor light','腳步要輕',
 'Mark time with plucked bass, guitar or harp. Hold notes with cello, viola or bass flute. Keep brushes on the bus and in the café. Save hand drum for the concert and festival. Use two to four players except on the solo ride home.',
 '用低音提琴撥弦、吉他或豎琴打拍。長音交給大提琴、中提琴或低音長笛。鼓刷留給巴士與咖啡館，手鼓等到音樂會和燈會才進來。每曲二至四位樂手，只有歸途是獨奏。'),
 ('Let the answer arrive','等一句回答',
 'Pass each phrase cleanly. Let Bunny and Cat first play together at the wedding. Damp tails on empty beats. Leave rider calls, stamps and the two-note frown to the game.',
 '前一位先收聲，後一位再接。小兔和小貓到了婚禮才第一次同時起音。標明空拍時，連尾音也要止住。乘客叫聲、蓋章聲與皺眉的兩個音都交給遊戲。'),
 ('Same clock, different steps','同一個拍子，不同的步伐',
 'Keep all venues in D major at 90 BPM. Count three quarter notes per bar. Vary the accents and rests. Clear the end of bar 48 for A4. Title and endings use 96 BPM and a silent last bar.',
 '六個場景都用 D 大調、90 BPM，每小節三個四分音符。以重音、音區和休止改變步伐。第 48 小節提早收聲，替下一輪的 A4 留位。標題與結局用 96 BPM，最後一小節全休。')
]
production=[
 ('Generate the lead first','先選主奏',
 'Use instrumental output. Paste one language from a single Styles block. Keep vocals and erhu out. Begin with 03, 06 and 18. Pick takes where the bus climbs, the café climbs to a late D5 and the concert waits two beats to answer. Reject extra fills in those gaps.',
 '選純器樂，每次只貼一個語言版本到 Styles。全套不用人聲或二胡。先做第 03、06、18 首。巴士向上走，咖啡館稍遲才到 D5，音樂會要等兩拍才回答。若空拍被過門填滿，就換一版。'),
 ('Build one performance per venue','每個場景用同一份演奏',
 'Pitches, tempos and lengths are production targets. Check them in an editor. Fit the chosen take to the chord chart, repair the pitches and separate or replay the parts. Build the bed and lead from the same grid. Keep 20 as one shared counterline.',
 '音高、速度與長度都是製作目標，需在編輯軟體核對。把選好的版本對準和弦表，修正音高，再分軌或重奏。伴奏和主旋律共用同一份節拍格，第 20 首只做一條共用對旋律。'),
 ('Cut the postcard','剪出明信片短句',
 'For v2, cut the sting from the matching new lead. The three changed entries on page 26 need a fresh lead before cutting. Check the tail from 2.80 seconds. Test 04 over 01. The other five lead into the next venue.',
 '短句從同一版新主旋律剪出。第 26 頁列出的三個變動段落，要先重錄主旋律再剪。從第 2.80 秒單聽尾段。將 04 疊在 01 上試聽，其餘五首接入下一個場景。'),
 ('Listen with the game','放回遊戲試聽',
 'Loop three times in mono. Fade 20 up as more seats work, then undo. Listen for the B3 G3 frown and the chain notes 90 ms apart. Daily Seat reuses its venue. At 100 of 144 lanterns play 21. Below 100 play 22.',
 '用單聲道循環三遍。滿意的乘客增加時推高 20，再試復原。確認能聽見皺眉的 B3 G3 和相隔 90 毫秒的連鎖音。每日座位沿用場景配樂。144 盞燈中集滿 100 盞就播 21，未滿則播 22。'),
 ('Deliver the edit','交付剪輯',
 'Keep lossless masters. Match Build 6 with stereo AAC at 32 kHz, 64 kbps in .m4a. Target −23 LUFS ±1 for music, true peaks at or below −6 dBTP. After replacing files, update the audio manifest and check the decoded loops and two-bar quotes.',
 '保留無損母帶。依第六版規格輸出 32 kHz、64 kbps 雙聲道 AAC，副檔名為 .m4a。音樂目標為 −23 LUFS ±1，真峰值不高於 −6 dBTP。換檔後更新音訊清單，檢查解碼後的循環接點和兩小節引句。')]
def time(t):return f'{t//60}:{t%60:02d}'
def read_rows(name):
    with (docs/name).open(encoding='utf-8',newline='') as f:return list(csv.DictReader(f))
melody=read_rows('melody.csv')
entry={v['entry_venue']:int(v['bar']) for v in melody if v['entry_venue']}
grid=[[r['chord'] for r in melody[j:j+8]] for j in range(0,48,8)]
voices=['Felt piano','Electric piano','Muted horn','Violin → harp','Flute','Glass bells']
places=['Bus','Café','Theater','Wedding','Ferry','Concert']
venues='bus cafe theater wedding ferry concert'.split()
def quote(k):
    i=entry[k]-1
    t=[melody[i+j]['tune_pitches'] for j in range(2)]
    old=[melody[i+j][k+'_pitches'] for j in range(2)]
    return t,old
quotes=[]
for i,k in enumerate(venues):
    pair,old=quote(k)
    quotes.append([places[i],f'{3*i+3:02} → {3*i+4:02}',f'{entry[k]:02}',time(2*(entry[k]-1)),' / '.join(pair),' / '.join(old)])
gridinfo=[
 ('Count from the file start','小節從檔案開頭數',
 'Use one chord per bar. Export each 48-bar layer from bar 1. On a first visit the game starts all three layers at the offset below. A return visit resumes the saved position.',
 '每小節一個和弦，三條音軌都從第 1 小節輸出。首次進場時一起跳到下表所示位置，再次進場則從上次停下的地方繼續。'),
 ('Contour changes','旋律走向對照',
 'The v2 prompts follow the written melody. Build 6 reverses selected bars before playback. Only the café, wedding and concert entry pairs change in this brief. The recordings remain unchanged.',
 '新版提示詞依照原譜。第六版播放前會把部分小節的音序倒轉。本次只調整咖啡館、婚禮和音樂會的進場短句，現有錄音維持原樣。'),
 ('Three shorter forms','三種短版曲式',
 'At 96 BPM the title uses bars 1–8 and 41–48. Lantern Night uses 1–24 and 41–48. Quiet Ride Home uses 1–8, 17–24 and 41–48. Rest the final bar of each new edit.',
 '在 96 BPM 的速度下，標題用第 1–8、41–48 小節。燈火之夜用第 1–24、41–48 小節。靜靜回家用第 1–8、17–24、41–48 小節。每首新版曲子的最後一小節全休。')]
roles={'opening':('Title','標題循環'),'base':('Bed','伴奏層'),'color':('Lead','主旋律層'),'sting':('Sting','到站短句'),'joy':('Joy','安心聲部'),'lanternNight':('Ending','燈會結局'),'quietRideHome':('Ending','歸途結局')}
labels=['still','light','moving','dancing','full']
def energy(c):
    parts=c['parts']
    n=len(parts)
    rhythm=c['texture']
    rhythm_section=any(s in ('Brushes','Hand drum') for s in parts)
    expected={'sparse':(1,), 'pulse':(2,), 'colour':(3,4), 'steady':(3,4), 'wide':(4,)}
    if n not in expected[rhythm] or rhythm_section!=(rhythm in ('steady','wide')):
        raise ValueError('D41 instrumentation conflict in '+c['id'])
    return 1+list(expected).index(rhythm)

master=json.loads((archive/'music-before.json').read_text())
cues=[]
for row in json.loads((docs/'cues.json').read_text()):
    num=row['id']
    info=master[num]
    name=Path(info['file']).stem
    role=name.split('-')[0]
    short,tc=roles[role]
    k=name.split('-')[-1]
    area,town,act,scope,a,b,c=chapters[k]
    pos=entry.get(k,1)
    bpm,n=info['bpm'],info['bars']
    tokens={'BPM':str(bpm),'BARS':str(n)}
    if k in venues:
        for j,p in enumerate(quote(k)[0],1):
            tokens['Q'+str(j)]=p
            for i,v in enumerate(p.split()):tokens['Q'+str(j)+'abc'[i]]=v
    if role=='sting':where='PLAY ONCE   /   '+('OPENING' if k=='bus' else 'INTO '+scope[:2])
    elif role in ('base','color'): where='STOPS '+scope+'    /    IN '+time((pos-1)*2)
    elif role=='opening':where='TITLE   /   JOURNEY MAP'
    elif role=='joy':where='ALL ROOMS   /   DAILY SEAT'
    else:where=scope+' LANTERNS'
    row.update(i=int(num),key=k,asset=name+'.m4a',e=energy(row),area=area,town=town,act=act,scope=scope,
               pic={'color':b,'sting':c}.get(role,a),n=n,bpm=bpm,dur=round(n*180/bpm),role=role,
               lead=short,tc=tc,short=short,pos=pos,where=where)
    for field in ('en','zh'):row[field]=row[field].format(**tokens)
    cues.append(row)

def parts_table():
    import io
    buf=io.StringIO()
    w=csv.writer(buf,lineterminator='\n')
    w.writerow(['cue','level','label','part_count','pattern','players'])
    for c in cues:w.writerow([c['id'],c['e'],labels[c['e']-1],len(c['parts']),c['texture'],' + '.join(c['parts'])])
    return buf.getvalue()
