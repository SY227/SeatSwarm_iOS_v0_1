from book import *
from html import escape as esc
import sys,os,subprocess,re,fitz
from playwright.sync_api import sync_playwright
import lint
from appendix import addenda,headings
N=35
shortFn=[c['fn'] for c in cues]
def mkpage(n,typ,top,content,foot='A SEAT IN THE SONG',bg=''):
    pg=f'<span class="pgn"><a href="#p3">CUE MAP</a>&nbsp;&nbsp;&nbsp;<span><b>{n:02}</b> / {N}</span></span>'
    if n==3:pg=pg.replace('<a href="#p3">CUE MAP</a>','')
    if typ=='cover':
        head=f'<div class="hero" style="background-image:url({(assets/bg).as_uri()})"></div><div class="ribbon">SEAT SWARM &nbsp; / &nbsp; ORIGINAL GAME SCORE &nbsp; · &nbsp; v2</div>'
    else: head=f'<header><div>SEAT SWARM &nbsp; / &nbsp; A SEAT IN THE SONG</div><div>{top}</div></header>'
    return f'<section id="p{n}" class="page {typ}">{head}<main>{content}</main><footer><div>{foot}</div>{pg}</footer></section>'
def body(en,tc):return f'<p class="en">{esc(en)}</p><p lang="zh-Hant" class="tc">{esc(tc)}</p>'
def para(obj):
    t,z,e,c=obj
    return f'<div class="para"><h3>{esc(t)}<span>{z}</span></h3>{body(e,c)}</div>'
def h(title,sub,kick):
    return f'<div class="kicker">{kick}</div><h1 class="big">{title}</h1><p class="csub" lang="zh-Hant">{sub}</p>'
def cover():
    inn=f"""<div class="kicker">SUNO PROMPT BOOK &nbsp; / &nbsp; OST v2 &nbsp; / &nbsp; 22 INSTRUMENTAL CUES</div>
    <h1>Seat Swarm</h1><h2>{subtitle}</h2><div class="sub" lang="zh-Hant">歌裡留個位 &nbsp;／&nbsp; 遊戲配樂提示詞集</div>
    <div class="line"></div>{body(premise,cpremise)}"""
    return mkpage(1,'cover','',inn,'SIX VENUES &nbsp; / &nbsp; 48 STOPS &nbsp; / &nbsp; TWO ENDINGS','Story/Menu.jpg')
def direction_page():
    inn=h('Leave a beat for a friend','留一拍，等朋友回答','MUSICAL DIRECTION &nbsp; / &nbsp; <span class="cn">配樂方向</span>')
    inn+=f'<div class="intro">{body(goal,cgoal)}</div>'
    a,b,e,z=direction[0]
    inn+=f"""<div class="motif"><h3>{a.upper()} &nbsp; / &nbsp; {b}<span>D major &nbsp;·&nbsp; 3/4</span></h3>
    <div class="notes">A4 &nbsp; C#5 &nbsp; E5 <i></i> B4 &nbsp; A4 <i></i> F#4 <i></i><em>REST &nbsp; / &nbsp; 休止</em></div>
    {body(e,z)}</div>"""
    inn+=''.join(map(para,direction[1:]))
    return mkpage(2,'editorial direction','MUSICAL DIRECTION &nbsp; / &nbsp; 配樂方向',inn,'THE WINDOW TUNE &nbsp; / &nbsp; PALETTE &amp; SILENCE')
def graph():
    xs=[26+i*31.1 for i in range(22)]
    pts=[(x,9+(5-c['e'])*15.6) for x,c in zip(xs,cues)]
    s='<svg viewBox="0 0 688 98" xmlns="http://www.w3.org/2000/svg">'
    for i in range(5):
        y=9+i*15.6
        s+=f'<path d="M18 {y}H685" stroke="#c0b9a8" stroke-width=".8"/><text x="1" y="{y+3}" fill="#176256" font-size="10">{5-i}</text>'
    for k in [1,4,7,10,13,16,19,20]:
        x=xs[k]-15.55
        s+=f'<path d="M{x} 3V77" stroke="#c0b9a8" stroke-width=".9"/>'
    s+='<polyline stroke="#095b54" stroke-width="2" fill="none" points="'+' '.join(f'{x},{y}' for x,y in pts)+'"/>'
    for n,(x,y) in enumerate(pts,1):
        col='#b13d20' if y<10 else '#075d55'
        s+=f'<circle cx="{x}" cy="{y}" fill="{col}" r="3.9"/><text text-anchor="middle" x="{x}" y="92" font-size="10" fill="{col}">{n:02}</text>'
    return s+'</svg>'
def map_page():
    inn=h('Campaign cue map','六個場景，兩條歸途','')
    inn+='<div class="blurb"><strong>Energy along the route</strong><div class="legend">1 &nbsp; still &nbsp;&nbsp; 2 &nbsp; light &nbsp;&nbsp; 3 &nbsp; moving &nbsp;&nbsp; 4 &nbsp; dancing &nbsp;&nbsp; 5 &nbsp; full</div></div>'+graph()
    inn+='<div class="nav">Select a cue to open its page. &nbsp; 點選曲名開啟提示詞。 &nbsp; <b>Bed</b> 伴奏 &nbsp; / &nbsp; <b>Lead</b> 主旋律 &nbsp; / &nbsp; <b>Sting</b> 到站短句</div>'
    inn+='<div class="mapgrid headings"><span>NO.</span><span>TITLE</span><span>ROLE</span><span>BPM · MODE · METER</span><span>BARS / S</span><span>LV.</span><span>WHAT THE PLAYER HEARS</span></div>'
    count=0
    for c,ff in zip(cues,shortFn):
        i=c['i']
        if i in (1,2,5,8,11,14,17,20):
            count+=1
            alt=' alt' if count%2==0 else ''
            left,right=(c['area'].upper(),f"{c['town']} &nbsp; / &nbsp; {c['scope']}")
            if i==1:left,right='PROLOGUE','啟程 &nbsp; / &nbsp; TITLE + MAP'
            if i==20:left,right='SHARED LAYER &amp; ENDINGS','安心聲部與兩個結局'
            inn+=f'<div class="chHead{alt}">{left}<span>{right}</span></div>'
        inn+=f"""<a class="mapgrid row{alt}" href="#p{i+3}"><span class="no">{i:02}</span><span class="tit">{c['title']}</span><span class="role">{c['short']}</span><span class="meta">{c['bpm']} · D major · 3/4</span><span class="len">{c['n']}/{c['dur']}</span><span class="level">{c['e']}</span><span class="function">{ff}</span></a>"""
    inn+='<div class="gridfoot">'+''.join(f'<a href="#p{n}">{n:02} &nbsp; {label}</a>' for n,label in [(2,'Direction'),(26,'Score'),(27,'Edit'),(28,'Mix'),(29,'Routing'),(31,'Files'),(34,'Energy'),(35,'Takes')])+'</div>'
    return mkpage(3,'editorial map','CAMPAIGN &nbsp; / &nbsp; 曲目總覽',inn,'SCORE INDEX &nbsp; / &nbsp; 22 CUES')
def cuepage(c):
    k=c['key'];i=c['i'];act=c['act']
    label='VENUE '+act if act.isnumeric() else act
    pos={'opening':'74%','bus':'52%','cafe':'54%','theater':'43%','wedding':'46%','ferry':'53%','concert':'62%','joy':'52%','lanternNight':'58%','quietRideHome':'67%'}[k]
    if c['role']=='base':pos='27%' if k in ('theater','concert','wedding') else '40%'
    if c['role']=='sting':pos={'bus':'65%','cafe':'62%','theater':'32%','wedding':'42%','ferry':'63%','concert':'56%'}[k]
    img=(assets/c['pic']).as_uri()
    x='100%' if k=='bus' and c['role']=='sting' else '50%'
    image=f'background-image:linear-gradient(0deg,rgba(9,35,35,.94) 0%,rgba(11,36,36,.49) 36%,rgba(5,21,19,0) 85%),linear-gradient(90deg,rgba(10,39,39,.34),transparent 82%),url({img});background-position:{x} {pos}'
    contents=f"""<div class="banner" style="{image}"><h2>{c['area']}</h2><div class="bcn">{c['town']} · {c['tc']}</div></div>
    <div class="head"><div class="num">{i:02}</div><div><h1>{c['title']}</h1><div class="subtitle" lang="zh-Hant">{c['zt']}</div></div></div>
    <div class="info"><span><b>{c['lead']}</b></span><span>{c['bpm']} BPM</span><span>D major</span><span>3/4</span><span>{c['n']} bars</span><span>{c['dur']} s</span><span>LV {c['e']}</span></div>
    <div class="moment"><div class="eyebrow">MOMENT &nbsp; / &nbsp; <span class="cn">遊戲時刻</span></div>{body(c['mo'],c['zm'])}</div>
    <div class="block eblock"><div class="eyebrow">SUNO STYLES &nbsp; / &nbsp; ENGLISH</div><p class="prompt">{esc(c['en'])}</p></div>
    <div class="block zblock"><div class="eyebrow">SUNO <span class="cn">提示詞</span> &nbsp; / &nbsp; <span class="cn">繁體中文</span></div><p class="prompt" lang="zh-Hant">{esc(c['zh'])}</p></div>
    <div class="listen"><div class="eyebrow">LISTEN FOR &nbsp; / &nbsp; <span class="cn">試聽重點</span></div>{body(c['ear'],c['ze'])}</div>"""
    if i in (6,7,12,13,18,19):
        target,ref=quote(k)
        contents+=f'''<div class="variant"><b>V2 TARGET &nbsp; <span class="cn">新版</span></b> &nbsp; <span class="n">{' / '.join(target)}</span> &nbsp;&nbsp;&nbsp; <b>BUILD 6 &nbsp; <span class="cn">現有錄音</span></b> &nbsp; <span class="n">{' / '.join(ref)}</span></div>'''
    return mkpage(3+i,'cue',label+' &nbsp; / &nbsp; '+c['where'],contents,'<span class="path">app/Assets/Sound/Drive/'+c['asset']+'</span>')
def table(cls,columns,rows):
    a='<table class="'+cls+'"><thead><tr>'+''.join('<th>'+esc(z)+'</th>' for z in columns)+'</tr></thead><tbody>'
    return a+''.join('<tr>'+''.join('<td>'+esc(v)+'</td>' for v in r)+'</tr>' for r in rows)+'</tbody></table>'
def grid_page():
    s=h('One clock for six rooms','和弦表與進場位置','MASTER SCORE &nbsp; / &nbsp; 90 BPM · D MAJOR · 3/4')
    s+=para(gridinfo[0])+table('harm',['BARS']+['+'+str(j) for j in range(8)],[[f'{n*8+1:02}–{n*8+8:02}']+r for n,r in enumerate(grid)])
    s+=para(gridinfo[1])+table('quotes',['VENUE','CUES','BAR','IN','V2 TARGET / 新版音序','BUILD 6 / 現有錄音'],quotes)
    s+=para(gridinfo[2])
    return mkpage(26,'editorial grid','ARRANGEMENT &nbsp; / &nbsp; 編曲底稿',s,'48 BARS &nbsp; / &nbsp; 96 SECONDS')
def end_page():
    s=h('From Suno to the game','從生成、剪接到實機試聽','PRODUCTION NOTES &nbsp; / &nbsp; BUILD 6')
    s+=''.join(map(para,production))
    s+='<div class="endnote"><b>3/4</b> &nbsp; Seconds = bars × 3 × 60 ÷ BPM &nbsp; / &nbsp; 每小節三拍<br>90 BPM &nbsp; 2 bars = 4 s &nbsp; · &nbsp; 48 bars = 96 s &nbsp; · &nbsp; tail = 2.80–4.00 s</div>'
    return mkpage(27,'editorial end','PRODUCTION &nbsp; / &nbsp; 製作',s,'SEAT SWARM &nbsp; / &nbsp; BUILD 6 &nbsp; / &nbsp; FOX FORGE STUDIO')
def writebook():
    pages=[cover(),direction_page(),map_page(),*map(cuepage,cues),grid_page(),end_page(),*addenda(mkpage,table,h)]
    assert len(pages)==N
    content='<!doctype html><html lang="en"><head><meta charset="UTF-8"><title>Seat Swarm | A Seat in the Song</title><style>'+(here/'style.css').read_text()+'</style></head><body>'+''.join(pages)+'</body></html>'
    (dist/'typeset.html').write_text(content)
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=os.environ.get('OST_CHROMIUM'),headless=True,args=['--no-sandbox','--disable-gpu','--allow-file-access-from-files'])
        page=browser.new_page(viewport={'width':794,'height':1123},device_scale_factor=1)
        page.goto((dist/'typeset.html').as_uri(),wait_until='load');page.emulate_media(media="print")
        page.evaluate('document.fonts.ready');page.wait_for_timeout(350)
        inspect=page.evaluate("""() => Array.from(document.querySelectorAll('.page')).map((p,i)=>{
            let b=p.querySelector('main').getBoundingClientRect(),f=p.querySelector('footer').getBoundingClientRect()
            return [i+1,Math.round(f.y-b.bottom),Array.from(p.querySelectorAll('main *')).filter(e=>e.scrollWidth-e.clientWidth>1 && e.clientWidth>0 && e.nodeName!=='svg' && !e.closest('svg')).map(e=>e.className), [...p.querySelectorAll('.prompt')].map(e=>Math.round(e.clientHeight/parseFloat(getComputedStyle(e).lineHeight))) ]
        })""")
        print('Clearance in px',[(n,left) for n,left,wide,lines in inspect]);print('Check width',[(n,wide) for n,left,wide,l in inspect if wide])
        print('Bad maps',page.evaluate("""()=>[...document.querySelectorAll('.mapgrid.row span')].filter(s=>s.getBoundingClientRect().height>20).map(s=>s.innerText)"""))
        page.pdf(path=str(dist/'raw.pdf'),prefer_css_page_size=True,print_background=True,display_header_footer=False,scale=1)
        browser.close()
    file=fitz.open(dist/'raw.pdf')
    print('pages',len(file),'links on map',len(file[2].get_links()),file[0].rect)
    assert len(file)==N
    toc=[[1,'Seat Swarm — A Seat in the Song',1],[1,'Musical direction 配樂方向',2],[1,'Campaign cue map 曲目總覽',3]]
    for c in cues:
        if c['i'] in [1,2,5,8,11,14,17,20,21]:
            toc.append([1,'Endings 結局' if c['i']==21 else (c['area']+' '+c['town']),c['i']+3])
        toc.append([2,c['id']+'  '+c['title']+'  '+c['zt'],c['i']+3])
    toc.extend([[1,'Harmony and quotes 和弦表與進場位置',26],[1,'Production notes 製作',27]])
    toc.extend([[1,t+' '+z,28+j] for j,(t,z,_) in enumerate(headings)])
    file.set_toc(toc)
    file.set_metadata({'title':'Seat Swarm OST v2 — A Seat in the Song | 歌裡留個位','author':'Seat Swarm','subject':'22 instrumental Suno cues in English and Traditional Chinese','keywords':'Seat Swarm, Build 6, Suno, game music, score, 繁體中文'})
    if any(left<6 or wide for _,left,wide,_ in inspect) and not os.environ.get('OST_DRAFT'):
        raise ValueError("Unresolved page overflow. Check fonts and print CSS.")
    file.save(lint.BOOK,garbage=4,deflate=True)
    (docs/'parts.csv').write_text(parts_table(),encoding='utf8')
    with fitz.open(lint.BOOK) as final:
        texts=[p.get_text() for p in final]
    facts={'numbers':lint.numeric(texts),'sources':lint.sources()}
    (docs/'facts.json').write_text(json.dumps(facts,sort_keys=True,ensure_ascii=False)+'\n',encoding='utf8')
if __name__=='__main__': writebook()
