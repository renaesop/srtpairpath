// Independent oracle: enumerate legal full partitions, no dynamic programming.
import { audit } from '../_build/js/release/build/srtpairpath.js'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { performance } from 'node:perf_hooks'
const report = (a,b,offset=0,limit=250) => JSON.parse(audit(a,b,offset,limit))
const load = lang => readFileSync(new URL('../examples/harbor.'+lang+'.srt',import.meta.url),'utf8')
const example=report(load('en'),load('zh'))
assert.deepEqual(example.pairs.map(p=>p.kind),['one_to_one','split','source_only','join','one_to_one'])
assert.deepEqual(example.pairs.map(p=>p.review),[false,true,true,true,true])
assert.equal(example.pairs[4].start_delta_ms,400)
const stamp=ms=>new Date(ms).toISOString().slice(11,23).replace('.',',')
const toSrt=rows=>rows.map(([s,e],i)=>[String(i+1),stamp(s)+' --> '+stamp(e),'line '+i].join('\n')).join('\n\n')
let seed=80224
function rand(n){ seed=(Math.imul(seed,1664525)+1013904223)>>>0; return seed%n }
function track(n){ let s=rand(450); return Array.from({length:n},()=>{s+=rand(701);const from=s; s+=130+rand(1450);return [from,s]}) }
function candidates(x,y) {
  if (!x.length || !y.length) return 1300
  if ([x,y].some(v=>v.length===2&&(v[1][0]<v[0][1]||v[1][0]-v[0][1]>500)))return Infinity
  for (const [s,e] of x) for (const [t,u] of y) {
    if ((Math.min(e,u)-Math.max(s,t))/Math.min(e-s,u-t)<0.5)return Infinity
  }
  return Math.abs(x[0][0]-y[0][0])+Math.abs(x.at(-1)[1]-y.at(-1)[1])+380*(x.length+y.length-2)
}
let paths=0
function optimum(a,b){
  let record=Infinity
  function visit(i,j,total){
    if(i===a.length&&j===b.length){paths++;record=Math.min(record,total);return}
    for(const [da,db] of [[1,0],[0,1],[1,1],[1,2],[2,1]]){
      if(i+da>a.length||j+db>b.length)continue
      const charge=candidates(a.slice(i,i+da),b.slice(j,j+db))
      if(charge!==Infinity)visit(i+da,j+db,total+charge)
    }
  }
  visit(0,0,0)
  return record
}
let count=0
for(let i=0;i<1000;i++){
  const a=track(rand(5)+1),b=track(rand(6)),offset=rand(1101)-550
  const logical=b.map(row=>row.map(n=>n-offset))
  const r=report(toSrt(a),toSrt(b),offset)
  assert.deepEqual(r.errors,[])
  assert.equal(r.cost,optimum(a,logical))
  let p=0,q=0,sum=0
  for(const item of r.pairs){
    const x=item.left.length,y=item.right.length
    sum+=candidates(a.slice(p,p+x),logical.slice(q,q+y))
    assert.deepEqual(item.left,Array.from({length:x},(_,n)=>p+n+1))
    assert.deepEqual(item.right,Array.from({length:y},(_,n)=>q+n+1))
    p+=x;q+=y
  }
  assert.equal(p,a.length);assert.equal(q,b.length);assert.equal(sum,r.cost);count++
}
const long=track(1600), text=toSrt(long)
const start=performance.now(), result=report(text,text),runtimeMs=Math.round(performance.now()-start)
assert.equal(result.pairs.length,long.length)
assert.equal(result.cost,0)
assert.ok(result.pairs.every(p=>!p.review))
const huge=toSrt(track(2000))
assert.equal(report(huge,huge).errors[0].reason,'matrix_limit')
console.log(JSON.stringify({example:'passed',seed:80224,comparisons:count,enumeratedPaths:paths,longTrackPairs:result.pairs.length,runtimeMs,overLimitRejected:true}))

import { reviewSheet } from '../web/markers.mjs'
const sheet=reviewSheet(example).trimEnd().split('\r\n')
assert.equal(sheet.length,5)
assert.equal(sheet[1],'split\t2\t\t12\t13\t3000\t3000\t0\t0\t0')
assert.equal(sheet[2],'source_only\t3\t\t\t\t6700\t\t0\t\t')
assert.equal(sheet[4],'time_shift\t6\t\t15\t\t12100\t12500\t0\t400\t390')
assert.ok(!reviewSheet(report(load('en').replace('early','=BAD_COLUMN'), '')).includes('BAD_COLUMN'))
assert.equal(reviewSheet(report(text,text)).trim().split('\n').length,1)
assert.throws(()=>reviewSheet(report('invalid','')))
