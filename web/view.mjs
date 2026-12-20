const el=id=>document.getElementById(id)
const names={one_to_one:'已对齐',split:'译文拆分',join:'译文合并',source_only:'原文未配对',target_only:'译文未配对'}
const issues={invalid_or_duplicate_id:'序号错误或重复',incomplete_block:'缺少时间或字幕正文',invalid_interval:'时间格式错误或结束时间不晚于开始时间',non_monotone_start:'开始时间倒序',unexpected_arrow_in_text:'正文中含时间箭头，请检查空行分隔',input_limit:'单轨上限为 200 万个 UTF-16 单元，或时间参数越界',matrix_limit:'字幕段数超出上限，请分段校对',empty_input:'两份字幕都是空的'}
const clock=n=>(n<0?'−':'')+[Math.floor(Math.abs(n)/3600000),Math.floor(Math.abs(n)/60000)%60,Math.floor(Math.abs(n)/1000)%60].map(x=>String(x).padStart(2,'0')).join(':')+'.'+String(Math.abs(n)%1000).padStart(3,'0')
const txt=(tag,cn,text)=>{const node=document.createElement(tag);node.className=cn;node.textContent=text;return node}
const data={},version={A:0,B:0},problems={}
let result, indexA,indexB, only=false, page=0, delayTimer
const size=60
function part(ids,index,letter) {
  const cell=document.createElement('div')
  if(!ids.length) {cell.append(txt('span','muted','本轨无对应片段'));return cell}
  const rows=ids.map(n=>index.get(n))
  const title=letter+ids.join(' + '+letter)+' · '+clock(rows[0].start)+' – '+clock(rows.at(-1).stop)
  cell.append(txt('div','time',title),document.createTextNode(rows.map(r=>r.text).join('\n')))
  return cell
}
function paint(){
  el('lines').replaceChildren()
  el('pager').hidden=true
  el('all').setAttribute('aria-pressed',String(!only))
  el('warnings').setAttribute('aria-pressed',String(only))
  if(!result||result.errors.length)return
  const rows=result.pairs.filter(p=>!only||p.review)
  if(!rows.length){el('lines').append(txt('p','empty','没有需要复核的片段。'));return}
  const head=txt('div','line head','')
  for(const title of ['原文 A','译文 B','校对结果'])head.append(txt('div','',title))
  el('lines').append(head)
  for(const pair of rows.slice(page*size,page*size+size)) {
    const row=txt('div','line',''),status=txt('div','','')
    const title=pair.kind==='one_to_one'&&pair.review?'时间偏移':names[pair.kind]
    status.append(txt('span','state'+(pair.review?' warn':''),title))
    const sign=n=>(n>0?'+':'')+n
    if(pair.start_delta_ms!=null)status.append(txt('div','delta','起 '+sign(pair.start_delta_ms)+' / 止 '+sign(pair.end_delta_ms)+' ms'))
    row.append(part(pair.left,indexA,'A'),part(pair.right,indexB,'B'),status)
    el('lines').append(row)
  }
  el('pager').hidden=rows.length<=size
  el('prev').disabled=!page;el('next').disabled=(page+1)*size>=rows.length
  el('where').textContent=(page+1)+' / '+Math.ceil(rows.length/size)
}
function fail(text){
  el('offer').hidden=true;result=null; el('timing').hidden=true;el('sheet').disabled=el('download').disabled=true
  el('error').textContent=text;el('error').hidden=false;paint()
}
function run(){
  clearTimeout(delayTimer)
  if(problems.A||problems.B){fail(problems.A||problems.B);return}
  if(['offset','limit'].some(k=>!el(k).value||!el(k).checkValidity()))return fail('请填写有效整数。延迟范围为 ±600000，容差范围为 0 至 60000 毫秒。')
  const off=el('offset').valueAsNumber,tol=el('limit').valueAsNumber
  result=JSON.parse(audit(data.A,data.B,off,tol))
  result.tolerance_ms=tol
  if(result.errors.length){
    fail(result.errors.slice(0,10).map(e=>(e.line?(e.track==='source'?'原文':'译文')+'第 '+e.line+' 行 · ':'')+issues[e.reason]).join('\n'));return
  }
  const proposed=result.suggested_delay_ms
  el('offer').hidden=proposed==null || off===proposed
  el('apply').textContent='试用延迟 '+proposed+' 毫秒'
  el('sheet').disabled=el('download').disabled=false;el('error').hidden=true;el('timing').hidden=false
  const {source,target,pairs}=result
  indexA=new Map(source.map(row=>[row.id,row]));indexB=new Map(target.map(row=>[row.id,row]))
  el('counts').textContent='原文 '+source.length+' 条  ·  译文 '+target.length+' 条  ·  '
  el('counts').append(txt('strong','',pairs.filter(p=>p.review).length+' 组待复核'))
  const a=data.A===examples.A,b=data.B===examples.B
  el('sourceLabel').textContent=a&&b?'示例字幕 · 夜航':a||b?'一轨仍为示例':'本地字幕'
  const min=Math.min(source[0]?.start??Infinity,(target[0]?.start??Infinity)-off)
  const max=Math.max(...source.map(c=>c.stop),...target.map(c=>c.stop-off))
  el('first').textContent=clock(min);el('last').textContent=clock(max)
  for(const [id,rows,shift,flag] of [['A',source,0,'source_only'],['B',target,off,'target_only']]){
    const missing=new Set(pairs.filter(p=>p.kind===flag).flatMap(p=>id==='A'?p.left:p.right))
    const lane=el('track'+id);lane.replaceChildren()
    for(const cue of rows){
      const item=txt('i',missing.has(cue.id)?'flag':'','')
      item.style.left=100*(cue.start-shift-min)/(max-min)+'%'
      item.style.width=100*(cue.stop-cue.start)/(max-min)+'%'
      item.title=id+cue.id+' '+clock(cue.start)+' – '+clock(cue.stop)
      lane.append(item)
    }
  }
  page=0;paint()
}
function reset(){
  for(const k of ['A','B']){
    version[k]++;problems[k]='';data[k]=examples[k];el(k).value=''
    el('name'+k).textContent=k==='A'?'harbor.en.srt':'harbor.zh.srt'
  }
  only=false;el('offset').value='0';el('limit').value='250';run()
}
for(const k of ['A','B']){
  el('pick'+k).onclick=()=>el(k).click()
  el(k).onchange=async()=>{
    const file=el(k).files[0];if(!file)return
    const ticket=++version[k]
    el('name'+k).textContent=file.name
    problems[k]='读取中…';fail(problems[k])
    try {
      if(file.size>8000000)throw Error()
      const raw=new TextDecoder('utf-8',{fatal:true}).decode(await file.arrayBuffer())
      if(version[k]!==ticket)return
      problems[k]='';data[k]=raw
    } catch {
      if(version[k]!==ticket)return
      problems[k]=k+' 轨需要不超过 8 MB 的 UTF-8 字幕。'
    }
    run()
  }
}
for(const k of ['offset','limit']) el(k).oninput=()=>{
  el('offer').hidden=true;el('sheet').disabled=el('download').disabled=true;clearTimeout(delayTimer);delayTimer=setTimeout(run,180)
}
el('all').onclick=()=>{only=false;page=0;paint()}
el('warnings').onclick=()=>{only=true;page=0;paint()}
for(const k of ['prev','next'])el(k).onclick=()=>{page+=k==='next'?1:-1;paint();el('lines').scrollIntoView()}
el('apply').onclick=()=>{
  if(result?.suggested_delay_ms==null)return
  el('offset').value=result.suggested_delay_ms
  run()
}
el('reset').onclick=reset
function downloadReview(sheet){
  if(!result)return
  const content=sheet?reviewSheet(result):JSON.stringify(result,null,2)
  const type=sheet?'text/tab-separated-values;charset=utf-8':'application/json'
  const url=URL.createObjectURL(new Blob([content],{type}))
  const a=document.createElement('a');a.href=url
  a.download='srtpairpath-review.'+(sheet?'tsv':'json');a.click()
  setTimeout(()=>URL.revokeObjectURL(url),1000)
}
el('download').onclick=()=>downloadReview(false)
el('sheet').onclick=()=>downloadReview(true)
reset()
