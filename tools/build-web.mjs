import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
const url=path=>new URL('../'+path,import.meta.url)
const read=path=>readFileSync(url(path),'utf8')
const examples={A:read('examples/harbor.en.srt'),B:read('examples/harbor.zh.srt')}
const engine=read('_build/js/release/build/srtpairpath.js')
const binding=engine.match(/export\s*\{\s*([\w$]+)\s+as\s+audit\s*\}/)?.[1]
if(!binding)throw Error('Check the generated ES module for the audit export')
const source=read('web/view.html')
  .replace('/* ENGINE */',()=>engine+"\nconst audit="+binding+";")
  .replace('/* SAMPLES */',()=> 'const examples='+JSON.stringify(examples).replaceAll('<','\\u003c'))
  .replace('/* VIEW */',()=>read('web/markers.mjs')+'\n'+read('web/view.mjs'))
if((source.match(/<\/script>/gi)||[]).length!==1)throw Error('Unexpected embedded script boundary')
mkdirSync(url('dist/'),{recursive:true})
writeFileSync(url('dist/srtpairpath.html'),source)
