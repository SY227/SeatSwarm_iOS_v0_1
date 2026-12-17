"""Package the original Build 6 music alongside the two-language cue sheets."""
from book import cues, assets
from pathlib import Path
import argparse, base64, csv, json, html, hashlib, os
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--linked", action="store_true", help="Use relative media URLs in the project instead of embedding files")
parser.add_argument("--check", action="store_true", help="Test the existing output in place")
args = parser.parse_args()
from collections import defaultdict

root=Path(__file__).resolve().parents[2]
docs=root/'docs'/'ost'
drive=assets/'Sound'/'Drive'
with (docs/'melody.csv').open(encoding='utf-8', newline='') as source:
    melody=list(csv.DictReader(source))

def phrase(cue):
    """Show the printed TUNE order and the performed order at each entry."""
    if cue['role'] not in ('color', 'sting'):
        return None
    venue=cue['key']
    pos=next(i for i,row in enumerate(melody) if row['entry_venue']==venue)
    if pos+1 != cue['pos']:
        raise ValueError('Wrong first-visit bar for '+venue)
    def pair(field):
        return ' / '.join(r[field] for r in melody[pos:pos+2])
    target, performed=pair('tune_pitches'),pair(venue+'_pitches')
    if target != performed:
        return dict(bar=pos+1,target=target,performed=performed)
    return None

manifest=json.loads((drive/'manifest.json').read_text())
def data(path,kind):
    original=path.read_bytes()
    if path.suffix=='.m4a':
        assert hashlib.sha256(original).hexdigest()==manifest[path.name]
    if args.linked:
        return Path(os.path.relpath(path, docs)).as_posix()
    return 'data:'+kind+';base64,'+base64.b64encode(original).decode('ascii')
def payload(d):
    return json.dumps(d,separators=(',',':'),ensure_ascii=False).replace('<',r'\u003c')
def script(id,blob):
    return '<script type="application/json" id="'+id+'">'+blob+'</script>'
el=html.escape
groups=defaultdict(list)
media=[]
for c in cues:
    groups[(c['area'],c['town'])].append(c)
    media.append(script('music-'+c['id'],data(drive/c['asset'],'audio/mp4')))
pictures=sorted({c['pic'] for c in cues})
for i,p in enumerate(pictures):
    media.append(script('img-'+str(i),data(assets/p,'image/jpeg')))
sounds=assets/'Sound'/'Six'
clips={'original':sounds/'hmm.wav', 'candidate':docs/'audition'/'hmm.wav', 'reward':sounds/'chain3.wav'}
for name,path in clips.items():
    media.append(script('wav-'+name,data(path,'audio/wav')))
pages=[{**c,'picture':pictures.index(c['pic']), 'comparison':phrase(c)} for c in cues]
if [p['id'] for p in pages if p['comparison']] != ['06','07','12','13','18','19']:
    raise ValueError('The set of OST v2 melody differences changed. Review the score before publishing.')
media.append(script('cue-list',payload(pages)))
nav=[]
select=[]
for (name,zh),members in groups.items():
    nav.append(f'<h3>{el(name)} <span lang="zh-Hant">{el(zh)}</span></h3>')
    select.append(f'<optgroup label="{el(name)} · {el(zh)}">')
    for c in members:
        num=c['id']
        nav.append(f'<a id="link{num}" href="#cue-{num}"><span>{num}</span><span>{el(c["title"])}</span></a>')
        select.append(f'<option value="{num}">{num} · {el(c["title"])} ／ {el(c["zt"])}</option>')
    select.append('</optgroup>')
template=r'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="description" content="Seat Swarm, A Seat in the Song, OST v2. Twenty-two bilingual Suno cue sheets with the original Build 6 game audio.">
<title>Seat Swarm · OST v2 · A Seat in the Song</title>
<style>
:root{--paper:#faf7ef;--side:#f2eee2;--teal:#123d3c;--ink:#132f32;--faint:#49605a;--red:#ab3822;--line:#d4cdbb;--gold:#fbd28b;--serif:Georgia,"Iowan Old Style","Liberation Serif",serif;--sans:"DM Sans",-apple-system,BlinkMacSystemFont,"Segoe UI",Arial,"PingFang TC","Noto Sans CJK TC",sans-serif;--mono:"DM Mono","SFMono-Regular",Consolas,monospace}
*{box-sizing:border-box}
html{background:var(--paper);color:var(--ink);font:16px/1.48 var(--sans);-webkit-text-size-adjust:100%}
body,h1,h2,h3,p{margin:0}
a,button,select,input{font:inherit;color:inherit}
button,select,input[type=range]{cursor:pointer}
button,a{touch-action:manipulation}
a{text-decoration:none}
button{border:1px solid transparent;background:none;padding:0}
button,select,a{border-radius:2px}
:focus-visible{outline:3px solid #cc6c31;outline-offset:3px}
button:disabled{cursor:default;opacity:.43}
svg{width:18px;height:18px;flex:none;vertical-align:middle;fill:none;stroke:currentColor;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
[hidden]{display:none!important}
::selection{background:#ffdf9d;color:#102c2c}
.layout{display:grid;grid-template-columns:285px minmax(0,1fr);max-width:1600px;margin:auto}
aside{background:var(--side);border-right:1px solid var(--line);height:100vh;height:100dvh;position:sticky;top:0;display:flex;flex-direction:column;min-width:0}
.mast{display:flex;align-items:center;padding:23px 16px 20px;color:var(--ink);gap:10px;border-top:4px solid var(--red)}
.mast img{width:50px;height:54px;object-fit:contain}
.mast b{font:700 29px/1.1 var(--serif);letter-spacing:-1px}
.mast small{display:block;margin-top:4px;font-size:11px;color:var(--faint)}
.tiny{font:700 11px/1.45 var(--sans);text-transform:uppercase;letter-spacing:1.35px}
.mobile-picker{display:none}
nav{padding:0 12px 28px;overflow-y:auto;scrollbar-width:thin;scrollbar-color:#b8b69d transparent}
nav h3{border-top:1px solid var(--line);font-size:10.5px;letter-spacing:.9px;text-transform:uppercase;color:var(--faint);padding:11px 7px 5px;display:flex;gap:4px;justify-content:space-between;align-items:center;font-weight:700;line-height:1.35;margin-top:9px}
nav h3:first-child{margin-top:0}
nav h3 span{font-size:11px;letter-spacing:.4px;font-weight:500}
nav a{display:flex;gap:9px;align-items:baseline;line-height:1.33;font-weight:500;font-size:13.5px;color:var(--ink);margin:2px 0;padding:8px 8px 8px 6px;border-left:3px solid transparent}
nav a span:first-child{font:12px var(--mono);color:var(--red)}
nav a:hover{background:#e3decb}
nav a[aria-current]{background:#fffaf0;border-color:var(--red);color:var(--red);font-weight:700}
nav a:focus-visible{outline-offset:0}
main{min-width:0;max-width:1190px;width:100%;margin:0 auto;padding:0 clamp(24px,3vw,48px) 30px}
.top{min-height:62px;display:flex;align-items:center;justify-content:space-between;gap:14px}
.top .tiny{color:var(--teal)}
.top .tiny span{color:var(--red)}
.pager{display:flex;align-items:center;gap:8px;white-space:nowrap}
.pager output{font:12px var(--mono);margin:0 4px}
.pager button{display:flex;align-items:center;justify-content:center;border:1px solid var(--line);width:34px;height:32px}
.pager button:not([disabled]):hover{background:var(--teal);color:white;border-color:var(--teal)}
.hero{position:relative;isolation:isolate;background:var(--teal);color:#fffaf1;min-height:clamp(164px,14vw,220px);display:flex;flex-direction:column;justify-content:center;padding:22px clamp(24px,3vw,43px);overflow:hidden}
.hero>img,.hero:after{z-index:-2;position:absolute;top:0;left:0;width:100%;height:100%;object-fit:cover}
.hero:after{content:"";z-index:-1;background:linear-gradient(90deg,rgba(5,33,37,.95),rgba(8,35,36,.79) 35%,rgba(9,33,33,.2) 74%,rgba(0,0,0,.07))}
.hero h1{font:700 clamp(31px,3.5vw,53px)/1.05 var(--serif);letter-spacing:-1.2px;max-width:78%;text-wrap:balance;text-shadow:0 2px 5px #0a29292b}
.hero h1:focus{outline:0}
.hero .tiny{margin-bottom:12px;color:var(--gold);letter-spacing:2px}
.hero #zt{margin-top:8px;letter-spacing:1px;font-size:16px;font-weight:600}
.tempo{padding:14px 0;display:flex;flex-wrap:wrap;align-items:baseline;row-gap:8px;border-bottom:1px solid var(--line);font:13px/1.25 var(--mono);color:var(--teal)}
.tempo>span{white-space:nowrap}
.tempo>span:before{content:"·";color:#8b8476;margin:0 13px}
.tempo strong{font:700 13px/1.4 var(--sans);color:var(--red)}
.energy{display:inline-flex;align-items:center}
#level{display:inline-flex;gap:3px;height:13px;align-items:end;margin-left:8px}
#level i{width:4px;background:#cec9b9}
#level .on{background:var(--red)}
.moment,.listen{padding:16px 0;display:grid;grid-template-columns:126px 1fr;column-gap:20px;align-items:start}
.moment h2,.listen h2{color:var(--teal);padding-top:3px}
.moment h2 span,.listen h2 span{display:block;letter-spacing:1px;margin-top:4px;font-weight:500;color:var(--faint)}
.moment p,.listen p{font-size:15px;line-height:1.5}
.moment p+p,.listen p+p{font-size:14px;color:var(--faint);margin-top:4px;line-height:1.6}
.player{display:flex;align-items:center;flex-wrap:wrap;gap:16px 18px;background:var(--teal);color:#fffaf1;padding:13px 17px}
.player button:focus-visible,.player input:focus-visible{outline-color:var(--gold)}
#play{width:42px;height:42px;background:var(--gold);color:var(--teal);flex:none;display:inline-flex;justify-content:center;align-items:center}
#play svg{width:20px;height:20px;fill:currentColor;stroke:none}
#play:hover{background:white}
.source{display:flex;align-items:center;gap:12px;flex:none}
.source b{display:block;color:var(--gold);letter-spacing:1px;font-size:10.5px}
.source span{font-size:12px}
#file{font-family:var(--mono);font-size:12px;letter-spacing:-.25px}
.timeline{display:flex;flex:1 1 210px;gap:12px;align-items:center}
.timeline time{font:12px var(--mono);color:#f9edcf;font-variant-numeric:tabular-nums}
#seek{appearance:none;-webkit-appearance:none;display:block;flex:1;min-width:44px;width:100%;margin:0;background:transparent;height:30px}
#seek::-webkit-slider-runnable-track{height:3px;background:linear-gradient(to right,var(--gold) var(--progress,0%),#678282 var(--progress,0%))}
#seek::-webkit-slider-thumb{appearance:none;-webkit-appearance:none;border-radius:50%;background:var(--gold);height:13px;width:13px;margin-top:-5px}
#seek::-moz-range-track{height:3px;background:#678282}
#seek::-moz-range-progress{background:var(--gold);height:3px}
#seek::-moz-range-thumb{border:0;background:var(--gold);height:13px;width:13px}
.actions{display:flex;gap:8px;margin-left:auto}
.actions button{display:inline-flex;align-items:center;justify-content:center;gap:7px;min-width:36px;min-height:35px;border-color:#799491;padding:6px 9px;font-size:12px;white-space:nowrap;font-weight:600;color:#fffaf1}
.actions button:hover{border-color:white}
.actions button[aria-pressed=true]{color:var(--gold);border-color:var(--gold);background:#315553}
.notes{font-size:12px;line-height:1.4;color:var(--faint);margin:10px 0 17px}
.notes b{color:var(--ink)}
.cards{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px;align-items:stretch}
.card{background:#f0eadb;border-left:3px solid var(--red);padding:16px 19px 18px;display:flex;flex-direction:column;min-width:0}
.card.tc{border-color:var(--teal);background:#e8ede2}
.card header{display:flex;gap:8px;justify-content:space-between;align-items:center;margin-bottom:13px;flex-wrap:wrap}
.card .tiny{color:var(--red);font-size:11.5px;letter-spacing:1px}
.tc .tiny{color:var(--teal)}
.card p{font:17px/1.45 var(--serif);user-select:text;overflow-wrap:break-word}
.card.tc p{font:15px/1.75 var(--sans);letter-spacing:.1px}
.copy{background:var(--red);color:white;display:flex;align-items:center;gap:6px;justify-content:center;padding:7px 10px;font-size:12px;line-height:1.3;font-weight:600;min-height:33px}
.copy svg{width:15px;height:15px}
.tc .copy{background:var(--teal)}
.copy:hover{box-shadow:0 0 0 2px #14433933}
.copy:active{opacity:.8}
.listen{margin-top:18px;border-top:1px solid var(--line)}
footer{display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap;font:11px/1.5 var(--mono);color:var(--faint);border-top:1px solid var(--line);padding-top:15px;overflow-wrap:anywhere}
#toast{position:fixed;bottom:22px;left:50%;transform:translateX(-50%);background:var(--teal);max-width:90%;width:max-content;font-size:14px;color:white;line-height:1.4;padding:11px 16px;box-shadow:0 3px 24px #091b1e3b;z-index:10}
#toast:empty{display:none}
@media(min-width:1450px){.layout{grid-template-columns:305px minmax(0,1fr)}nav a{font-size:14px}.card p{font-size:18px}.card.tc p{font-size:16px}}
@media(max-width:1180px){.layout{grid-template-columns:259px minmax(0,1fr)}nav a{font-size:13px}nav h3{font-size:10px}.mast{padding-inline:13px}.mast b{font-size:26px}.mast small{font-size:10.5px}.mast img{width:44px}.cards{gap:13px}.card{padding:14px}.tempo>span:before{margin:0 8px}.card .tiny{font-size:10.5px;letter-spacing:.6px}.card p{font-size:16px}.card.tc p{font-size:14px}.moment,.listen{grid-template-columns:100px 1fr;gap:10px}.player{gap:10px 12px}.player input{min-width:80px}}
@media(max-width:1020px){.layout{display:block}aside{position:static;height:auto;flex-direction:row;align-items:center;justify-content:space-between;padding:0 24px;gap:14px;border-top:4px solid var(--red);border-bottom:1px solid var(--line);border-right:none}.mast{border:0;padding:11px 0;gap:8px}nav{display:none}.mobile-picker{display:block;min-width:0}.mobile-picker select{color:var(--teal);background:#fffdf6;border:1px solid #bdb9a8;padding:9px 6px;width:100%;font-size:14px;text-overflow:ellipsis}.top{min-height:49px}.hero h1{font-size:39px}.tempo{font-size:12px}.player{padding:12px}.card .tiny{font-size:11px}}
@media(max-width:735px){main{padding:0 16px 25px}aside{padding:0 16px}.mast b{font-size:23px}.mast img{width:36px;height:42px}.mast small{display:none}.mobile-picker{flex:1;max-width:360px}.mobile-picker select{font-size:16px}.cards{grid-template-columns:1fr}.card p{font-size:17px}.card.tc p{font-size:15px}.moment,.listen{display:block}.moment h2,.listen h2{display:flex;gap:8px;align-items:center;margin-bottom:5px;padding-top:0}.moment h2 span,.listen h2 span{margin-top:0}.player .timeline{order:3;flex:1 0 100%}.hero h1{font-size:34px;max-width:92%}.hero{padding:22px}.energy{white-space:nowrap}.tempo>span:before{margin:0 7px}.tiny{font-size:10.5px;letter-spacing:1px}.actions button{font-size:11.5px;padding:6px 7px}.hero:after{background:linear-gradient(90deg,rgba(5,33,37,.91),rgba(8,35,36,.65) 48%,rgba(9,33,33,.19))}.card .tiny{font-size:11.5px}}
@media(max-width:580px){aside{display:block;padding-bottom:11px}.mast{padding:5px 0}.mast small{display:block;margin-top:1px}.mast b{font-size:22px;line-height:1}.mobile-picker{max-width:100%}.mobile-picker select{padding:7px}.top{gap:6px;min-height:52px}.pager{gap:4px}.pager output{font-size:11px}.pager button{width:33px;height:34px}.top .tiny{font-size:10px;letter-spacing:1px}.hero{min-height:154px;padding:18px}.hero h1{font-size:29px;max-width:100%;letter-spacing:-.6px}.hero .tiny{font-size:10px;letter-spacing:1.5px;margin-bottom:8px}.hero #zt{font-size:15px}.hero:after{background:linear-gradient(90deg,rgba(5,33,37,.9),rgba(8,35,36,.6) 55%,rgba(9,33,33,.4))}.tempo{column-gap:13px;padding:11px 0;font-size:12px}.tempo>span:before{display:none}.tempo strong{font-size:12px}.tempo>strong{flex-basis:100%}.moment,.listen{padding:12px 0}.moment p,.listen p{font-size:14px}.moment p+p,.listen p+p{font-size:13.5px}.player{gap:5px 8px}.source{gap:9px}.source b{font-size:9px;letter-spacing:.75px}.source #file{font-size:10.5px}#play{width:36px;height:36px}.actions{gap:6px}.actions button{min-height:34px;min-width:32px;padding:5px}.actions button span.long{display:none}.actions svg{width:16px}.card{padding:14px 15px}.notes{margin:9px 0 13px}.card header{margin-bottom:10px}.card .tiny{font-size:11px}.copy{font-size:12px}footer{font-size:10px}.listen{margin-top:14px}}
@media(max-width:370px){aside{padding-inline:11px}main{padding-inline:11px}.top .tiny{letter-spacing:.5px}.player{padding:10px}.source #file{font-size:10px}.actions{gap:4px}.actions button{padding:4px}.hero h1{font-size:27px}.card{padding:12px 11px}.timeline{gap:7px}.top{gap:4px}}
.compare{display:grid;grid-template-columns:1fr 1fr;gap:13px 24px;background:#f1ecdf;padding:13px 18px;margin-bottom:16px;border-top:1px solid var(--line)}
.compare h2{grid-column:1/-1;color:var(--faint);font:600 12.5px/1.4 var(--sans)}
.compare .part b{display:block;font:600 12px var(--sans);color:var(--teal);margin-bottom:5px}
.compare .part:first-of-type b{color:var(--red)}
.compare .part output{display:block;font:14px/1.4 var(--mono);letter-spacing:-.1px}
.audition{padding:11px 0;border-top:1px solid var(--line);font-size:13px}
.audition summary{cursor:pointer;color:var(--teal);font-weight:600;padding:5px 0}
.audition summary:hover{color:var(--red)}
.audition p{margin:6px 0;color:var(--faint)}
.choices{display:flex;gap:10px;flex-wrap:wrap;margin:11px 0}
.choices button{display:flex;align-items:center;gap:8px;font-weight:600;color:var(--teal);border:1px solid #b7b79e;padding:8px 12px;min-height:42px;line-height:1.4;text-align:left}
.choices button svg{fill:currentColor;stroke:none;width:12px;height:12px}
.choices button span span{font-size:12px;font-weight:500;display:block}
.choices button:hover{border-color:var(--teal)}
.choices button[aria-pressed=true]{background:var(--teal);color:white}
@media(max-width:735px){.compare{grid-template-columns:minmax(0,1fr);padding:11px 12px;gap:10px}.choices button{flex:1 1 120px}}
</style>
</head>
<body>
<svg xmlns="http://www.w3.org/2000/svg" width="0" height="0" aria-hidden="true" style="position:absolute;width:0;height:0;overflow:hidden">
<symbol id="back" viewBox="0 0 24 24"><path d="M15 5l-7 7 7 7"/></symbol>
<symbol id="forward" viewBox="0 0 24 24"><path d="M9 5l7 7-7 7"/></symbol>
<symbol id="copies" viewBox="0 0 24 24"><rect x="8" y="8" width="12" height="13" rx="1"/><path d="M16 5V3H4v13h1"/></symbol>
<symbol id="playIcon" viewBox="0 0 24 24"><path d="M6 3l15 9-15 9z"/></symbol>
<symbol id="pauseIcon" viewBox="0 0 24 24"><path d="M5 3h5v18H5zM14 3h5v18h-5z"/></symbol>
<symbol id="repeatIcon" viewBox="0 0 24 24"><path d="M3 12V9a4 4 0 014-4h13l-3-3m3 3l-3 3M21 12v3a4 4 0 01-4 4H4l3 3m-3-3l3-3"/></symbol>
</svg>
<div class="layout">
<aside>
<div class="mast"><img alt="" src="__DUCK__"><div><b>Seat Swarm</b><small>A Seat in the Song · <span lang="zh-Hant">歌裡留個位</span></small></div></div>
<nav aria-label="Campaign cue map">__NAV__</nav>
<div class="mobile-picker"><select id="picker" aria-label="Choose a cue">__PICKER__</select></div>
</aside>
<main id="main">
<div class="top">
<div class="tiny">OST v2 <span>／</span> Suno <span lang="zh-Hant">配樂提示詞</span></div>
<div class="pager"><button id="prev" aria-label="Previous cue" title="Previous cue"><svg aria-hidden="true"><use href="#back"/></svg></button><output id="page" aria-label="Cue number"></output><button id="next" aria-label="Next cue" title="Next cue"><svg aria-hidden="true"><use href="#forward"/></svg></button></div>
</div>
<section aria-labelledby="title">
<header class="hero">
<img id="hero" alt="">
<div class="tiny" id="area"></div>
<h1 id="title" tabindex="-1"></h1>
<div id="zt" lang="zh-Hant"></div>
</header>
<div class="tempo">
<strong><span id="lead"></span> · <span id="tc" lang="zh-Hant"></span></strong>
<span id="bpm"></span><span>D major</span><span>3/4</span><span id="bars"></span><span id="dur"></span>
<span class="energy">Energy<span id="level"></span></span>
</div>
<section class="moment">
<h2 class="tiny">Moment <span lang="zh-Hant">遊戲片刻</span></h2><div><p id="mo"></p><p id="zm" lang="zh-Hant"></p></div>
</section>
<section aria-label="Original Build 6 reference audio">
<div class="player">
<div class="source">
<button id="play" type="button" title="Play" aria-label="Play reference"><svg aria-hidden="true"><use id="toggle" href="#playIcon"/></svg></button>
<div><b class="tiny">Build 6 reference</b><span id="file"></span></div>
</div>
<div class="timeline"><time id="now">0:00</time><input type="range" id="seek" aria-label="Seek in the original game audio" min="0" max="30" value="0" step="0.01"><time id="end">0:30</time></div>
<div class="actions">
<button id="jump" type="button" hidden></button>
<button id="loop" aria-label="Repeat this recording" title="Repeat this recording" aria-pressed="false"><svg aria-hidden="true"><use href="#repeatIcon"/></svg><span class="long">Loop</span></button>
</div>
<audio id="audio" preload="metadata" hidden></audio>
</div>
<p class="notes">These are <b>Build 6 recordings</b>. No new music is installed. For Suno, choose Instrumental and paste one language into Styles. <span lang="zh-Hant">試聽第六版原聲。音樂維持原版，請選一種語言貼入 Suno。</span></p>
</section>
<section id="comparison" class="compare" hidden aria-labelledby="comparison-title">
<h2 id="comparison-title"><span id="barsCompared"></span> · The note order changes in the new prompt. <span lang="zh-Hant">新版提示詞改用原譜的音序。</span></h2>
<div class="part"><b>OST v2 target · <span lang="zh-Hant">新版目標</span></b><output id="targetNotes"></output></div>
<div class="part"><b>Build 6 recording · <span lang="zh-Hant">第六版錄音</span></b><output id="playedNotes"></output></div>
</section>
<div class="cards">
<section class="card">
<header><h2 class="tiny">Suno Styles / English</h2><button class="copy" id="copyEN" aria-label="Copy English prompt"><svg aria-hidden="true"><use href="#copies"/></svg><span>Copy English</span></button></header>
<p id="en" tabindex="-1"></p>
</section>
<section class="card tc" lang="zh-Hant">
<header><h2 class="tiny">Suno 提示詞 / 繁體中文</h2><button class="copy" id="copyZH" aria-label="複製繁體中文提示詞"><svg aria-hidden="true"><use href="#copies"/></svg><span>複製繁中</span></button></header>
<p id="zh" tabindex="-1"></p>
</section>
</div>
<section class="listen">
<h2 class="tiny">Listen for <span lang="zh-Hant">試聽重點</span></h2><div><p id="ear"></p><p id="ze" lang="zh-Hant"></p></div>
</section>
<details class="audition" id="audition">
<summary>Audition only · Frown and reward <span lang="zh-Hant">／ 試聽皺眉聲與連鎖音</span></summary>
<p>Start at low volume. Compare the three files at the same setting, outside the game mix. Candidate A is for listening review only.</p>
<p lang="zh-Hant">請先調低音量，再以相同設定比較三個原始音檔。這裡未套用遊戲混音，A 版僅供試聽。</p>
<div class="choices" role="group" aria-label="Compare three sound effects">
<button type="button" data-wav="original" aria-pressed="false"><svg aria-hidden="true"><use href="#playIcon"/></svg><span>Build 6 frown<span lang="zh-Hant">第六版皺眉聲</span></span></button>
<button type="button" data-wav="candidate" aria-pressed="false"><svg aria-hidden="true"><use href="#playIcon"/></svg><span>Candidate A<span lang="zh-Hant">A 版皺眉聲</span></span></button>
<button type="button" data-wav="reward" aria-pressed="false"><svg aria-hidden="true"><use href="#playIcon"/></svg><span>Three-rider chain<span lang="zh-Hant">三人連鎖音</span></span></button>
</div>
<audio id="sample" preload="none" hidden></audio>
</details>
<footer><span id="target"></span><span id="where"></span></footer>
</section>
</main>
</div>
<div id="toast" aria-live="polite" role="status"></div>
<noscript>Enable JavaScript to select a cue, listen and copy prompts.</noscript>
__MEDIA__
<script>
'use strict';
const $=id=>document.getElementById(id);
const cues=JSON.parse($('cue-list').textContent);
const audio=$('audio'),seek=$('seek');
let index=-1, toastTimer, jumpAt=0;
function clock(seconds){
  const x=Math.max(0,Math.floor(seconds+0.0001));
  return Math.floor(x/60)+':'+String(x%60).padStart(2,'0')
}
function notify(message,ms=2400){
  clearTimeout(toastTimer);$('toast').textContent=message;
  toastTimer=setTimeout(()=>$('toast').textContent='',ms);
}
function playback(){
  const on=!audio.paused&&!audio.ended;
  $('play').setAttribute('aria-label',on?'Pause reference':'Play reference');
  $('play').title=on?'Pause':'Play';
  $('toggle').setAttribute('href',on?'#pauseIcon':'#playIcon')
}
function progress(){
  const dur=cues[index].dur;
  const t=audio.ended?dur:Math.min(dur,audio.currentTime||0);
  $('now').textContent=clock(t);seek.value=t;
  seek.setAttribute('aria-valuetext',clock(t)+' of '+clock(dur));
  seek.style.setProperty('--progress',(100*t/dur)+'%');
}
function repeat(on){
  audio.loop=on;
  $('loop').setAttribute('aria-pressed',String(on));
}
const sample=$('sample'), choices=Array.from(document.querySelectorAll('[data-wav]'));
function resetChoices(){
  for(const button of choices)button.setAttribute('aria-pressed','false')
}
function stopSample(){
  sample.pause();resetChoices()
}
function show(){
  const n=cues.findIndex(c=>location.hash==='#cue-'+c.id);
  const nextIndex=n<0?0:n;
  if(index===nextIndex)return;
  const cue=cues[nextIndex];
  if(index>=0)$('link'+cues[index].id).removeAttribute('aria-current');
  audio.pause();stopSample();$('audition').open=false;index=nextIndex;repeat(false);notify('');
  const phrase=cue.comparison;
  $('comparison').hidden=!phrase;
  $('barsCompared').textContent=phrase?'Bars '+phrase.bar+'–'+(phrase.bar+1):'';
  $('targetNotes').textContent=phrase?phrase.target:'';
  $('playedNotes').textContent=phrase?phrase.performed:'';
  document.title=cue.id+' · '+cue.title+' | Seat Swarm · OST v2';
  for(const k of ['title','zt','mo','zm','en','zh','lead','tc','ear','ze','where'])$(k).textContent=cue[k];
  $('hero').src=$('img-'+cue.picture).textContent;
  $('hero').style.objectPosition=cue.key==='opening'?'70% 65%':cue.key==='lanternNight'?'50% 69%':'50% 52%';
  $('area').textContent=cue.area+'  /  '+cue.town;
  $('page').textContent=cue.id+' / '+cues.length;
  $('picker').value=cue.id;
  $('prev').disabled=index===0;$('next').disabled=index===cues.length-1;
  const link=$('link'+cue.id);
  link.setAttribute('aria-current','page');
  if(link.getClientRects().length)link.scrollIntoView({block:'nearest'});
  window.scrollTo({top:0,behavior:'instant'});
  $('bpm').textContent=cue.bpm+' BPM';$('bars').textContent=cue.n+' bars';$('dur').textContent=cue.dur+' s';
  $('level').setAttribute('role','img');$('level').setAttribute('aria-label',cue.e+' out of 5');$('level').replaceChildren();
  for(let i=0;i<5;i++){
    const bar=document.createElement('i');bar.style.height=(5+i*2)+'px';bar.className=i<cue.e?'on':'';
    $('level').append(bar)
  }
  $('file').textContent=cue.asset;
  $('target').textContent='app/Assets/Sound/Drive/'+cue.asset;
  const sting=cue.role==='sting',venue=['base','color'].includes(cue.role);
  $('loop').hidden=sting;$('jump').hidden=!venue&&!sting;
  jumpAt=sting?cue.dur-1.2:(cue.pos-1)*2;
  $('jump').textContent=sting?'Last 1.2 s':'Bar '+cue.pos+' · '+clock(jumpAt);
  $('jump').title=sting?'Play the ending used when every rider is happy':'Play from the first-visit entry bar';
  $('jump').setAttribute('aria-label',$('jump').title+' at '+jumpAt+' seconds');
  seek.max=cue.dur;$('end').textContent=clock(cue.dur);
  audio.src=$('music-'+cue.id).textContent;
  audio.load();progress();playback()
}
function navigate(i){
  if(i>=0&&i<cues.length)location.hash='cue-'+cues[i].id;
}
for(const button of choices){
  button.onclick=async()=>{
    const stop=button.getAttribute('aria-pressed')==='true';
    audio.pause();stopSample();
    if(stop)return;
    button.setAttribute('aria-pressed','true');
    sample.src=$('wav-'+button.dataset.wav).textContent;
    try{await sample.play()}catch(e){
      if(e.name!=='AbortError'){resetChoices();notify('Could not play the effect. Please open the downloaded reader in a browser.')}
    }
  }
}
sample.addEventListener('ended',resetChoices);
$('audition').ontoggle=()=>{if(!$('audition').open)stopSample()};
async function play(){
  stopSample();
  try{await audio.play()}
  catch(e){if(e.name!=='AbortError')notify('The browser could not play this recording. Open the downloaded file in Safari or Chrome.',5000)}
}
$('play').onclick=()=>{if(audio.paused||audio.ended)play();else audio.pause()};
$('jump').onclick=()=>{audio.currentTime=jumpAt;progress();play()};
$('loop').onclick=()=>repeat(!audio.loop);
seek.oninput=()=>{audio.currentTime=Number(seek.value);progress()};
for(const e of ['loadedmetadata','timeupdate','seeked','ended'])audio.addEventListener(e,progress);
for(const e of ['play','pause','ended','emptied'])audio.addEventListener(e,playback);
$('picker').onchange=e=>navigate(Number(e.target.value)-1);
$('prev').onclick=()=>navigate(index-1);$('next').onclick=()=>navigate(index+1);
window.addEventListener('hashchange',show);
function selectPrompt(node){
  const range=document.createRange();range.selectNodeContents(node);
  const selection=window.getSelection();selection.removeAllRanges();selection.addRange(range)
}
async function copy(lang){
  const here=index,node=$(lang),s=node.textContent;
  let ok=false;
  if(window.isSecureContext&&navigator.clipboard?.writeText){
    try{await navigator.clipboard.writeText(s);ok=true}catch(e){}
  }
  if(index!==here)return;
  if(!ok){
    selectPrompt(node);
    try{ok=document.execCommand('copy')}catch(e){}
    if(ok)window.getSelection().removeAllRanges()
  }
  if(ok)notify(lang==='en'?'English prompt copied.':'已複製繁體中文提示詞。');
  else{
    node.scrollIntoView({block:'center'});selectPrompt(node);
    notify(lang==='en'?'Prompt selected. Press ⌘C or Ctrl+C, or choose Copy.':'已選取提示詞。請按 ⌘C、Ctrl+C 或選擇「複製」。',6300)
  }
}
$('copyEN').onclick=()=>copy('en');
$('copyZH').onclick=()=>copy('zh');
show();
</script>
</body>
</html>'''
result=(template.replace('__DUCK__',data(assets/'Cast'/'duckling0.png','image/png')).replace('__NAV__',''.join(nav)).replace('__PICKER__',''.join(select)).replace('__MEDIA__','\n'.join(media)))
out=(docs if args.linked else root/'dist')/'SeatSwarm_Suno_Reader.html'
out.parent.mkdir(exist_ok=True,parents=True)
if args.check:
    if result != out.read_text(encoding='utf8'):
        raise SystemExit("Regenerate the reader to match the approved prompts")
    print("Verified",out.name, "and the 22 reference hashes")
    raise SystemExit(0)
out.write_text(result,encoding='utf-8')
print('Wrote',out.name,'·',len(pages),'cues ·',len(pictures),'illustrations ·',out.stat().st_size,'bytes')
