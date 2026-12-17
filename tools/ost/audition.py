"""Compile an offline listening desk. No network calls, uploads or app changes."""
import argparse
from array import array
import base64
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor

from book import assets, cues, docs, root, dist, venues, quote

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--standalone', action='store_true', help='Embed the exact recordings and artwork')
parser.add_argument('--check', action='store_true', help='Require the existing edition to match')
args = parser.parse_args()
folder = docs/'integration'
store = root/'assets/ost-v2'
out = dist/'SeatSwarm_OST_v2_Listen.html' if args.standalone else folder/'Listen.html'
out.parent.mkdir(parents=True, exist_ok=True)
versions = dict(v1=store/'v1', original=store/'input/game-ready', edit=store/'v2')
with (folder/'listening.csv').open(encoding='utf-8-sig', newline='') as f:
    reader = csv.DictReader(f)
    evaluation = list(reader)
    fields = reader.fieldnames
takes = {r['cue_id']:r['take'] for r in csv.DictReader((store/'input/measurements.csv').read_text().splitlines())}
notes = dict(re.findall(r'^###? (\d\d) · [^\n]+\n(?:(?!^## ).)*?^Listen for: ([^\n]+)', (store/'input/suno-cues.md').read_text(), re.S|re.M))
assert len(notes) == 22
media = []


def src(path):
    if not args.standalone:
        return Path(os.path.relpath(path, folder)).as_posix()
    mime = {'.m4a':'audio/mp4', '.png':'image/png', '.jpg':'image/jpeg'}[path.suffix]
    return f'data:{mime};base64,'+base64.b64encode(path.read_bytes()).decode('ascii')


def sound(path):
    # Display the peak envelope of the actual recording, not a stock waveform.
    samples = array('h', subprocess.check_output([
        'ffmpeg','-loglevel','error','-nostdin','-i',str(path),'-ac','1','-ar','2000','-f','s16le','-']))
    n = len(samples)
    peaks = [max(map(abs, samples[i*n//150:(i+1)*n//150])) for i in range(150)]
    assert max(peaks)>0
    stamp = hashlib.sha256(path.read_bytes()).hexdigest()
    return dict(hash=stamp,seconds=n/2000,wave=[round(100*math.sqrt(p/max(peaks))) for p in peaks])


def script(key, data):
    media.append('<script type="text/plain" id="'+key+'">'+data+'</script>')


def payload(value):
    return json.dumps(value, ensure_ascii=False, separators=(',', ':')).replace('<',r'\u003c')


rows = []
files = {}
images = []
for c in cues:
    n = c['id']
    art = c['pic']
    if art not in images:
        script('art'+str(len(images)), src(assets/art))
        images.append(art)
    row = {k:c[k] for k in ('id','title','zt','area','town','short','tc','asset','dur','bpm','key','parts')}
    k = c['key']
    row.update(note=notes[n], bar=c['pos'], pic=images.index(art),
               phrase=' / '.join(quote(k)[1]) if k in venues else '',
               take=takes.get(n,takes.get(f'{int(n)-1:02}')), voices={})
    rows.append(row)
    for version,d in versions.items():
        if version=='original' and c['role']=='sting':
            continue
        p=d/c['asset']
        files[n,version]=p
        script('audio'+n+version, src(p))
with ThreadPoolExecutor(max_workers=3) as pool:
    for (n, v), info in zip(files, pool.map(sound,files.values())):
        rows[int(n)-1]['voices'][v]=info
assert len(files)==60
for r in evaluation:
    if r['test_id'] not in ['LT-7','LT-8','LT-9','LT-10']:
        continue
    k = 'original' if r['version']=='original' else 'edit'
    if r['sha256']!=rows[int(r['cue_id'])-1]['voices'][k]['hash']:
        raise ValueError('Listening sheet needs the measured hash for '+r['cue_id']+' '+k)
template=r'''<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Seat Swarm · Listening room</title>
<style>
:root{--ink:#123a37;--pale:#f7f3e8;--bg:#fbf9f3;--line:#d7d4c6;--mute:#536862;--red:#ac3c24;--gold:#ffd689;--green:#11675a;--ser:Georgia,"Iowan Old Style",serif;--mono:"SFMono-Regular",Consolas,monospace}
*{box-sizing:border-box}
body,h1,h2,h3,p,button,input,select,textarea{margin:0;font:inherit;color:inherit}
body{font:15px/1.42 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;background:var(--bg);color:var(--ink);border-top:4px solid var(--red)}
button,select{cursor:pointer}
button,input,textarea,select{background:transparent;border:1px solid var(--line);border-radius:6px;padding:9px 13px;min-width:0;max-width:100%}
button{font-size:14px;font-weight:600;line-height:1.2;min-height:38px}
button:hover{border-color:var(--green);background:#e7efe8}
button:disabled{opacity:.44;cursor:default}
button[aria-pressed=true],.primary{background:var(--ink);border-color:var(--ink);color:white}
.primary:hover{background:#21534f}
:focus-visible{outline:3px solid #e18b34;outline-offset:2px}
[hidden]{display:none!important}
.top,.line,.arrows,.brand,.flex,.keys{display:flex;align-items:center;gap:12px}
.top,.line{justify-content:space-between}
.top{border-bottom:1px solid var(--line);padding:12px 4%;background:var(--pale)}
.brand img{width:47px;height:48px;object-fit:contain}
.brand b{display:block;font:700 26px/1 var(--ser);letter-spacing:-.6px}
small{font-size:13px;color:var(--mute)}
.label,h3,.tag,nav strong{font-size:11px;font-weight:750;letter-spacing:1.45px;text-transform:uppercase}
.label,h3{color:var(--green)}
main{display:grid;grid-template-columns:260px minmax(0,1fr);max-width:1400px;padding:24px 4%;gap:3.3%;margin:auto}
aside{position:sticky;top:12px;align-self:start;max-height:calc(100vh - 44px);overflow:auto;padding-right:14px;scrollbar-color:#c3c6b6 transparent;scrollbar-width:thin}
aside .line{padding:8px 1px 12px;border-bottom:1px solid var(--line)}
nav strong{display:block;color:var(--green);font-size:11px;margin:16px 0 5px 7px;letter-spacing:1px}
nav button{border:0;border-left:3px solid transparent;display:grid;grid-template-columns:26px auto;text-align:left;width:100%;border-radius:0 4px 4px 0;padding:10px 6px;font-size:13px;font-weight:500;line-height:1.3}
nav button[aria-current=true]{color:var(--red);background:#f7e8d5;border-left-color:var(--red);font-weight:700}
nav span,.time,.count{font:13px var(--mono)}
nav span{color:var(--red)}
#picker{display:none}
section{min-width:0}
.hero{position:relative;isolation:isolate;color:white;display:flex;align-items:flex-end;height:clamp(195px,25vh,270px);padding:25px 28px;border-radius:12px 12px 0 0;overflow:hidden;background:var(--ink)}
.hero img,.hero:after{position:absolute;inset:0;z-index:-2;width:100%;height:100%;object-fit:cover;object-position:50% 45%}
.hero:after{content:'';background:linear-gradient(5deg,rgba(3,36,33,.98),rgba(3,36,33,.60) 38%,transparent 80%);z-index:-1}
.tag{color:var(--gold);font-weight:800;text-shadow:0 1px 3px #132c27}
h1{font:700 clamp(26px,3.3vw,44px)/1.08 var(--ser);letter-spacing:-1px;margin:7px 0}
.arrows{position:absolute;right:18px;top:14px;gap:6px}
.arrows button{color:var(--ink);background:#fff9ecf0;border:0;font-size:23px;padding:3px 13px}
.arrows button:hover{background:white}
.player{padding:15px 23px 18px;border-radius:0 0 12px 12px;color:white;background:#0d3431}
.player .flex{gap:15px}
.player button{border-color:#ffffff4a;color:white;font-size:13px}
.player button:hover{background:#ffffff26;border-color:#fff8df}
#play{background:var(--gold);color:var(--ink);display:grid;place-items:center;width:48px;height:48px;border-radius:50%;padding:0;flex-shrink:0}
#play:hover{background:#ffe2ac}
#play svg{width:23px;fill:currentColor}
#wave{position:relative;flex:1;height:54px;min-width:70px}
#wave canvas,#wave input{position:absolute;inset:0;height:100%;width:100%;padding:0}
#wave input{opacity:0;cursor:pointer}
#wave:focus-within{outline:2px solid var(--gold)}
.keys{flex-wrap:wrap;gap:7px;margin-top:10px}
.time{font-size:12px;color:#f2e7cd;line-height:1.55;text-align:right}
#now{font-size:15px;color:white}
#state{margin-left:auto;font-size:12px;color:var(--gold)}
#source{display:grid;grid-template-columns:1fr 1fr 1fr;gap:7px;margin-top:15px}
#source button{font-size:15px;text-align:left;padding:12px 15px;line-height:1.3}
#source button small{display:block;margin-top:4px;font-size:12px;font-weight:400}
#source button[aria-pressed=true]{background:var(--green)}
#source button[aria-pressed=true] small{color:#e3f2ec}
#mode{margin:15px 0 8px;gap:7px;flex-wrap:wrap}
#mode button{font-weight:550;font-size:13px}
#description,#offline,#feedback{font-size:13px;color:var(--mute)}
#offline,#feedback{color:var(--red);margin-top:4px}
#venue{padding:6px 10px;font-size:13px}
#guide{margin-top:18px;padding:18px 20px;background:#f0ecdf;border-left:4px solid #d18b44;border-radius:0 7px 7px 0}
#guide .line{gap:6px;flex-wrap:wrap}
#guide p{margin:6px 0;font:19px/1.38 var(--ser)}
#phrase{font:14px/1.65 var(--mono);color:#93311b}
#sheet{margin:20px 0 6px;padding-top:16px;border-top:1px solid var(--line)}
h2{font:700 23px/1.3 var(--ser)}
#checks{display:flex;gap:8px;flex-wrap:wrap;margin:15px 0 10px}
#checks button{padding:8px 10px;font-size:13px}
#checks button.done:before{content:'• ';color:#d88a48}
#checks button[aria-pressed=true]{background:var(--green)}
#rule{margin:12px 0;line-height:1.5}
#meta{display:grid;grid-template-columns:1fr 1fr 155px;gap:10px}
label{display:block;font-size:13px;color:var(--mute)}
input,textarea{width:100%;display:block;margin:5px 0 10px;background:white;color:var(--ink);font-size:15px}
textarea{resize:vertical}
#form .flex{flex-wrap:wrap;gap:8px}
#form .flex span{font-size:13px;color:var(--green)}
#form button[data-result=FAIL]{color:var(--red)}
#form button[data-result=FAIL][aria-pressed=true]{color:white;background:var(--red)}
footer{border-top:1px solid var(--line);margin:18px 0;padding:12px 0;font-size:12px;color:var(--mute)}
footer p{margin-top:8px}
code{font:11px var(--mono);overflow-wrap:anywhere}
@media(max-width:1050px){main{grid-template-columns:218px minmax(0,1fr);gap:22px;padding:18px 2.5%}aside{padding-right:7px}}
@media(max-width:850px){main{display:block;padding:14px 4%}aside{position:static;max-height:none;padding:0;margin-bottom:14px}aside .line,nav{display:none}#picker{display:block;width:100%;font-size:16px}.hero{height:210px}.top{padding:10px 4%}}
@media(max-width:580px){body{font-size:14px}.brand{gap:7px}.brand img{width:36px;height:40px}.brand b{font-size:21px}.brand small{font-size:11px}.top .label{font-size:10px;max-width:96px;text-align:right}.hero{height:188px;padding:16px}.tag{font-size:10.5px;letter-spacing:.9px}.arrows{right:10px;top:10px}.arrows button{min-height:35px;padding:0 12px}.player{padding:10px 12px 13px}.player .flex{gap:11px}#play{width:41px;height:41px}#state{margin:0}.player .keys button{font-size:12px;padding:8px}.keys{gap:6px}.time{font-size:11px}#now{font-size:13px}#source{gap:5px;margin-top:10px}#source button{padding:9px 7px;font-size:14px}#source button small{font-size:11px}.line{flex-wrap:wrap}.label,h3{letter-spacing:1px}#mode{gap:6px;margin-top:10px}#mode button{font-size:12px;padding:7px 9px;min-height:36px}#guide{padding:12px 14px;margin-top:13px}#guide p{font-size:17px}#phrase{font-size:12px}#meta{grid-template-columns:1fr 1fr}#meta label:last-child{grid-column:1/-1}#meta input{font-size:16px}#meta label:last-child input{width:auto}#sheet h2{font-size:21px}#sheet>.line{gap:8px}#sheet>.line button{font-size:12px;padding:7px 9px}}
</style>
</head>
<body>
<header class="top"><div class="brand"><img src="__ICON__" alt=""><div><b>Seat Swarm</b><small>Listening room · 試聽室</small></div></div><div class="label">OST v2 &nbsp; / &nbsp; Review only</div></header>
<main>
<aside><div class="line"><h3>Track list</h3><span class="count">22 cues</span></div>
<nav id="tracks" aria-label="Soundtrack"></nav><select id="picker" aria-label="Choose cue"></select></aside>
<section>
<div class="hero"><img id="art" alt=""><div class="arrows"><button aria-label="Previous cue" id="prev">‹</button><button aria-label="Next cue" id="next">›</button></div>
<div><div id="group" class="tag"></div><h1 id="title"></h1><div id="zh" lang="zh-Hant"></div></div></div>
<div class="player">
<div class="flex"><button id="play" aria-label="Play"><svg viewBox="0 0 24 24"><path d="M6 3L21 12L6 21Z"/></svg></button>
<div id="wave"><canvas id="peaks" aria-hidden="true"></canvas><input id="seek" type="range" min="0" step=".01" value="0" aria-label="Position in track"></div>
<div class="time"><span id="now">0:00</span><br><span id="duration"></span></div></div>
<div class="keys"><button id="start">From start</button><button id="entry">Entry</button><button id="seam">Loop seam</button><button id="settle">Last 1.2 s</button><span id="state" role="status"></span></div></div>
<div id="source" aria-label="Choose recording"><button data-v="v1">Build 6<small>Shipped · v1</small></button><button data-v="original">Keeper<small id="take"></small></button><button data-v="edit">Edit<small id="length"></small></button></div>
<div id="mode" class="flex"><button data-m="solo">Solo</button><button data-m="mix">Venue × 2</button><button data-m="pair">With v1 joy &amp; sting</button><button data-m="intro">04 over 01</button><select id="venue" aria-label="Reference venue"></select></div>
<p id="description"></p><p id="offline" hidden>Local file mode uses browser playback. Use the standalone edition for sample-timed layers and loop tests.</p>
<div id="guide"><div class="line"><h3>Listen for &nbsp; / &nbsp; 試聽重點</h3><small id="parts"></small></div><p id="note"></p><div id="phrase"></div></div>
<div id="sheet">
<div class="line"><h2>Listening sheet</h2><button class="primary" id="export">Export CSV</button></div>
<small id="progress"></small><div id="checks"></div>
<form id="form"><p id="rule"></p>
<div id="meta"><label>Listener<input id="listener" required maxlength="100" autocomplete="off"></label><label>Device &amp; output<input id="device" placeholder="iPhone · speaker" required maxlength="160"></label><label>Date<input id="date" type="date" required></label></div>
<label>Listening notes<textarea id="notes" rows="2" maxlength="1800" placeholder="What did you hear at the handoff, entry or loop point?"></textarea></label>
<div class="flex"><button type="button" data-result="PASS" class="primary">Record pass</button><button type="button" data-result="FAIL">Record fail</button><button type="button" id="clear">Clear</button><span id="feedback" role="status"></span></div>
</form></div>
<footer><p id="stamp"></p><p>Only recorded decisions are exported. Export before closing. LT-11 and final device approval stay on the CSV for in-game checks. Nothing here changes the app or sends data.</p></footer>
</section></main>
__MEDIA__
<script>
'use strict'
const $=id=>document.getElementById(id), all=s=>Array.from(document.querySelectorAll(s)), txt=(id,s)=>$(id).textContent=s
const data=__ROWS__, sheet=__SHEET__, columns=__FIELDS__, embedded=__EMBED__
const native=!embedded&&location.protocol==='file:'
$('offline').hidden=!native
const rooms=[2,5,8,11,14,17].map(n=>data[n-1]), pad=n=>String(n).padStart(2,'0')
let c,v='edit',mode='solo',room=rooms[0],item,at=0,progress=0,epoch=0,ctx,playing=false,pending=false,started=0,sources=[],master,frame,total=0,startedAt=0
let prompted=false, lastDraw=0
const drafts=new Map()
const decoded=new Map(), played=new Set()
const z=()=>c.voices[v], url=(cue,version)=>$('audio'+cue.id+version).textContent
function format(n){return Math.floor(n/60)+':'+pad(Math.floor(n%60))}
function press(selector,q,desired){all(selector).forEach(el=>el.setAttribute('aria-pressed',String(el.dataset[q]===desired)))}
function label(t){txt('state',t)}
function draw(){
 const a=$('peaks'),r=a.parentNode.getBoundingClientRect(),w=Math.round(r.width*2),h=Math.round(r.height*2)
 if(a.width!==w)a.width=w
 if(a.height!==h)a.height=h
 const g=a.getContext('2d'), bars=(mode==='intro'?data[0].voices[v]:z()).wave, n=Math.min(bars.length,Math.floor(w/6)),dx=w/n
 g.clearRect(0,0,w,h)
 for(let i=0;i<n;i++){const height=Math.max(4,bars[Math.floor(i*bars.length/n)]*.9)
  g.fillStyle=(i/n)<=at/duration()?'#ffd689':'#90b9ac';g.fillRect(i*dx,(h-height)/2,Math.max(2,dx-2.5),height)}
 $('seek').value=at;txt('now',format(at))
}
function duration(){return mode==='intro'?data[0].dur:v==='original'?z().seconds:c.dur}
function stop(){
 epoch++;cancelAnimationFrame(frame)
 for(const node of sources){if(node.pause){node.pause();node.src=''}else{try{node.stop(); node.disconnect()}catch{}}}
 sources=[];master=null;playing=pending=false
 const b=$('play'); b.setAttribute('aria-label','Play');b.querySelector('path').setAttribute('d','M6 3L21 12L6 21Z')
 label('Paused')
}
function plans(){
 // Constant power stem gains at half comfort. No environmental or foley tracks.
 const i=Number(room.id),s=data[i+1],lead=data[i],joy=data[19]
 if(mode==='intro')return [[data[0],v,Math.sqrt(1-.18**2),0,false],[data[3],v,.18,0,false]]
 if(mode==='mix')return [[room,v,Math.sqrt(1-.42**2-.24**2),0,true],[lead,v,.42,0,true],[joy,v,.24,0,true]]
 if(mode==='pair'){
   const start=2*(room.bar-1), off=c.short==='Sting'?start:0
   const when=['Bed','Lead','Joy'].includes(c.short)?start:0
   return [[c,v,.71,0,false],[joy,'v1',.32,-off,false],[s,'v1',.42,when,false]]
 }
 return [[c,v,1,0,c.short!=='Sting']]
}
async function get(cue,version){
 const media=cue.voices[version]
 if(decoded.has(media.hash)){const value=decoded.get(media.hash);decoded.delete(media.hash);decoded.set(media.hash,value);return value}
 const link=url(cue,version), bytes=embedded?Uint8Array.from(atob(link.slice(link.indexOf(',')+1)), ch=>ch.charCodeAt(0)).buffer:await (await fetch(link)).arrayBuffer()
 if(crypto.subtle){
   const hash=[...new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))].map(x=>x.toString(16).padStart(2,'0')).join('')
   if(hash!==media.hash)throw Error('The recording has changed. Rebuild this listening sheet.')
 }
 const audio=await ctx.decodeAudioData(bytes)
 if(Math.abs(audio.duration-media.seconds)>.07)throw Error('Unexpected decoded duration. Use an AAC-capable browser.')
 while(decoded.size>=4)decoded.delete(decoded.keys().next().value)
 decoded.set(media.hash,audio);return audio
}
function monitor(){
 if(!playing)return
 const elapsed=(native?performance.now()/1000:ctx.currentTime)-started
 const pos=startedAt+Math.max(0,elapsed)
 if(pos>=total-.002){stop();at=0;progress=0;label('Finished');draw();return}
 at=pos%duration();progress=pos
 label(total>duration()?'Loop '+(Math.floor(pos/duration())+1)+' of 2':'Playing')
 if(performance.now()-lastDraw>40){draw();lastDraw=performance.now()}
 frame=requestAnimationFrame(monitor)
}
async function go(offset,second=0){
 stop()
 const ticket=epoch, len=duration(), plan=plans(), loops=plan[0][4]?2:1
 at=Math.min(Math.max(0,offset),len-.01);startedAt=at+(loops>1?second*len:0);progress=startedAt;total=loops*len
 pending=true;label('Loading…');draw()
 try{
  if(native){
   // Local file URLs cannot be fetched by Web Audio in most browsers.
   const els=plan.map(([cue,ver,g,delay,loop])=>{
     const a=new Audio(url(cue,ver));a.loop=loop;a.volume=g;a.preload='auto'
     a.currentTime=Math.max(0,at-delay)
     return a
   })
   sources=els;master=els[0]
   const loads=els.map((a,i)=>{
     const wait=plan[i][3]-at
     if(a.currentTime>=plan[i][0].dur&&!plan[i][4])return
     if(wait>0){setTimeout(()=>{if(ticket===epoch)a.play().catch(()=>label('Use standalone'))},1000*wait);return}
     return a.play()
   })
   await Promise.all(loads)
   if(ticket!==epoch)return
   started=performance.now()/1000
  }else{
   ctx=ctx||new (window.AudioContext||window.webkitAudioContext)()
   await ctx.resume()
   const buffers=await Promise.all(plan.map(([cue,ver])=>get(cue,ver)))
   if(ticket!==epoch)return
   started=ctx.currentTime+.07
   plan.forEach(([cue,ver,level,delay,loop],i)=>{
    const audio=buffers[i], node=ctx.createBufferSource(), gain=ctx.createGain()
    node.buffer=audio;node.loop=loop;node.loopStart=0;node.loopEnd=Math.min(len,audio.duration)
    gain.gain.value=level
    if(mode==='mix'&&second===0&&i<2)gain.gain.setValueAtTime(i===0?Math.sqrt(1-.61**2-.24**2):.61,started+len-at)
    if(mode==='mix'&&second===1&&i<2)gain.gain.value=i===0?Math.sqrt(1-.61**2-.24**2):.61
    node.connect(gain).connect(ctx.destination)
    const start=Math.max(0,at-delay)
    if(start>=audio.duration)return
    node.start(started+Math.max(0,delay-at),start)
    node.stop(started+total-startedAt)
    sources.push(node)
   })
  }
  played.add(z().hash);pending=false;playing=true
  const b=$('play');b.setAttribute('aria-label','Pause');b.querySelector('path').setAttribute('d','M5 3h5v18H5zM14 3h5v18h-5z')
  monitor()
 }catch(err){
  if(ticket===epoch){stop();label('Playback unavailable');txt('feedback',err.message+' Open the complete download in a browser with AAC support.')}
 }
}
function player(){
 if(!c.voices[v])v='edit'
 const mix=['Bed','Lead','Joy'].includes(c.short),intro=['01','04'].includes(c.id)
 if((mode==='mix'&&(!mix||v==='original'))||(mode==='intro'&&(!intro||v==='original'))||(mode==='pair'&&v==='v1'))mode='solo'
 press('#source button','v',v);press('#mode button','m',mode)
 $('venue').hidden=!(mode==='pair'&&!c.phrase||mode==='mix'&&c.short==='Joy')
 $('venue').value=room.id
 const entry=2*(room.bar-1)
 $('entry').hidden=!mix
 txt('entry','Entry · '+format(entry))
 $('settle').hidden=c.short!=='Sting'||mode==='intro'
 $('seam').hidden=c.short==='Sting'||mode==='pair'||mode==='intro'
 document.querySelector('[data-m="mix"]').hidden=!mix||v==='original'
 document.querySelector('[data-m="intro"]').hidden=!intro||v==='original'
 document.querySelector('[data-m="pair"]').hidden=v==='v1'
 document.querySelector('[data-v="original"]').disabled=!c.voices.original
 txt('take',c.voices.original?'Take '+c.take+' · '+c.voices.original.seconds.toFixed(2)+' s':'Lead cut only')
 txt('length',c.dur+' s · '+(c.short==='Sting'?'cut':'loop'))
 const msg={
   solo:v==='original'?'Suno keeper before loop edits. Times show decoded file lengths. Compare its join with the edit.':c.short==='Sting'?'Hear the complete arrival or play the settlement from 2.80 s.':'Play twice or jump to three seconds before the loop point.',
   mix:room.area+' · Bed, lead and joy for two laps at half comfort. '+(native?'Approximate browser mix.':'Lead gain moves from 0.42 to 0.61 on lap two.'),
   intro:'Title with the bus sting at 0.18 gain. Both use the selected edition.',
   pair:'Key check · '+room.area+' · Compare this file with Build 6 joy and the Build 6 sting at '+format(mix?entry:0)+'.'
 }
 txt('description',msg[mode])
 if(mode==='intro')txt('description',msg.intro+' The waveform below the picture follows cue 01.')
 txt('stamp','')
 const code=document.createElement('code')
 code.textContent='Cue '+c.id+' · '+c.asset+' · SHA-256 '+z().hash;$('stamp').append(code)
 const dur=duration()
 $('seek').max=dur;txt('duration',format(dur))
 at=Math.min(at,Math.max(0,dur-.1))
 progress=at
 draw();label('Ready')
}
const reviewable=sheet.filter(r=>['LT-7','LT-8','LT-9','LT-10'].includes(r.test_id))
const versionOf=r=>r.version==='original'?'original':'edit'
function evalName(r){
 if(r.test_id==='LT-10')return r.version==='edit-speaker'?'LT-10 · Speaker':'LT-10 · Headphones'
 return {'LT-7':'LT-7 · Key','LT-8':'LT-8 · Order','LT-9':'LT-9 · Voices'}[r.test_id]
}
function form(){
 const options=reviewable.filter(r=>r.cue_id===c.id&&versionOf(r)===v)
 if(!options.includes(item))item=options[0]
 txt('progress',reviewable.filter(r=>r.result).length+' of '+reviewable.length+' observations recorded · '+(v==='v1'?'Choose a keeper or edit to record a result.':v==='edit'?'Conformed edit':'Suno keeper'))
 $('checks').replaceChildren()
 for(const r of options){
  const b=document.createElement('button');b.textContent=evalName(r)
  b.classList.toggle('done',!!r.result);b.setAttribute('aria-pressed',String(item===r))
  b.onclick=()=>{item=r;form()};$('checks').append(b)
 }
 $('form').hidden=!item
 if(!item)return
 const rule={
  'LT-7':'Simon listens for D major and any clash with the shipped joy and sting. Use “With v1 joy & sting” above.',
  'LT-8':'Check the performed pitch order against the line above. Listen at the entry, then compare the lead with its sting.',
  'LT-9':'Listen for the listed instruments. Reject vocals and erhu.',
  'LT-10':'Check the join and the listening note above '+(item.version==='edit-speaker'?'on the iPhone speaker at 50% volume.':'on headphones.')+' Play two complete laps per venue. For stings, also check the last 1.2 seconds.'
 }
 txt('rule',rule[item.test_id])
 for(const id of ['listener','device','date'])if(item[id])$(id).value=item[id]
 $('notes').value=drafts.has(item)?drafts.get(item):item.notes
 press('[data-result]','result',item.result)
 txt('feedback',drafts.has(item)?'Draft · Record a decision to include this note.':item.result?'Recorded · '+item.result:'')
}
function select(id){
 stop();at=0
 c=data.find(x=>x.id===id)||data[0]
 if(c.phrase)room=rooms.find(x=>x.key===c.key)
 mode='solo';item=null;v=v==='original'&&!c.voices.original?'edit':v
 txt('group',c.id+'  /  '+c.area+'  ·  '+c.short)
 txt('title',c.title);txt('zh',c.zt+'  ·  '+c.town+'  ·  '+c.tc)
 $('art').src=$('art'+c.pic).textContent
 txt('note',c.note);txt('parts',c.parts.join('  ·  '))
 txt('phrase',['Lead','Sting'].includes(c.short)?'Played order  ·  '+c.phrase:'')
 $('picker').value=c.id
 all('nav button').forEach(b=>b.setAttribute('aria-current',String(b.dataset.cue===c.id)))
 document.title=c.id+' · '+c.title+' | Seat Swarm'
 const b=$('nav'+c.id),side=b.closest('aside')
 if(b.offsetTop<side.scrollTop||b.offsetTop+b.offsetHeight>side.scrollTop+side.clientHeight)side.scrollTop=b.offsetTop-side.clientHeight/2
 player();form()
}
function shift(dir){select(data[(Number(c.id)-1+dir+22)%22].id)}
let prevArea=''
for(const row of data){
 if(row.area!==prevArea){const h=document.createElement('strong');h.textContent=row.area;$('tracks').append(h);prevArea=row.area}
 const b=document.createElement('button');b.dataset.cue=row.id;b.id='nav'+row.id
 const num=document.createElement('span');num.textContent=row.id
 b.append(num,document.createTextNode(row.title));b.onclick=()=>select(row.id)
 $('tracks').append(b)
 $('picker').add(new Option(row.id+' · '+row.title+' / '+row.zt,row.id))
}
for(const r of rooms)$('venue').add(new Option(r.area,r.id))
$('venue').onchange=()=>{stop();room=rooms.find(x=>x.id===$('venue').value);at=0;player();go(0)}
$('picker').onchange=()=>select($('picker').value)
$('next').onclick=()=>shift(1);$('prev').onclick=()=>shift(-1)
$('play').onclick=()=>playing||pending?stop():go(at,progress>=duration()?1:0)
$('start').onclick=()=>go(0)
$('entry').onclick=()=>go((room.bar-1)*2)
$('settle').onclick=()=>go(2.80)
$('seam').onclick=()=>go(Math.max(duration()-3,0))
$('seek').oninput=()=>{if(playing||pending)stop();at=Number($('seek').value);draw()}
$('seek').onchange=()=>go(Number($('seek').value))
all('[data-v]').forEach(b=>b.onclick=()=>{
 const resume=playing||pending
 stop();v=b.dataset.v;item=null;player();form();if(resume)go(at)
})
all('[data-m]').forEach(b=>b.onclick=()=>{stop();mode=b.dataset.m;at=0;player();go(0)})
$('date').value=new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,10)
$('form').onsubmit=e=>e.preventDefault()
$('notes').oninput=()=>{
 if(!item)return
 if($('notes').value===item.notes)drafts.delete(item)
 else drafts.set(item,$('notes').value)
 txt('feedback',drafts.has(item)?'Draft · Record a decision to include this note.':'')
}
all('[data-result]').forEach(b=>b.onclick=()=>{
 if(!item||!$('form').reportValidity())return
 if(!played.has(z().hash))return txt('feedback','Listen to this version before recording a result.')
 if(item.test_id==='LT-7'&&!/simon/i.test($('listener').value))return txt('feedback','The key decision is reserved for Simon.')
 if(!['listener','device'].every(id=>$(id).value.trim()))return txt('feedback','Enter listener and device.')
 for(const id of ['listener','device','notes','date'])item[id]=$(id).value.trim()
 drafts.delete(item);item.result=b.dataset.result
 prompted=true;form()
})
$('clear').onclick=()=>{
 drafts.delete(item)
 for(const id of ['listener','device','date','result','notes'])item[id]=''
 prompted=true;form()
}
$('export').onclick=()=>{
 function csv(x){return '"'+(/^[=+@-]/.test(x)?"'":'')+x.replaceAll('"','""')+'"'}
 const bytes=[columns.join(','),...sheet.map(r=>columns.map(k=>csv(r[k])).join(','))].join('\r\n')+'\r\n'
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([bytes],{type:'text/csv;charset=utf-8'}))
 a.download='SeatSwarm_listening.csv';document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(a.href),60000)
 prompted=false
}
window.addEventListener('beforeunload',e=>{if(prompted||drafts.size){e.preventDefault();e.returnValue=''}})
window.addEventListener('pagehide',stop)
window.addEventListener('resize',draw)
select(location.hash.slice(1))
</script></body></html>
'''
result = (template.replace('__ICON__',src(assets/'Cast'/'duckling0.png'))
          .replace('__EMBED__',payload(args.standalone))
          .replace('__ROWS__',payload(rows)).replace('__SHEET__',payload(evaluation))
          .replace('__FIELDS__',payload(fields)).replace('__MEDIA__','\n'.join(media)))
if args.check:
    if out.read_text(encoding='utf8') != result:
        raise SystemExit('Listening page differs. Rebuild with tools/ost/audition.py')
else:
    out.write_text(result,encoding='utf8')
print('Verified' if args.check else 'Wrote',out.name,len(rows),'cues',len(files),'recordings',len(evaluation),'listening rows')
