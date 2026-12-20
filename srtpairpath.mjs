#!/usr/bin/env node
import { readFileSync,statSync } from 'node:fs'
import { audit } from './_build/js/release/build/srtpairpath.js'
import { reviewSheet } from './web/markers.mjs'
const usage='node srtpairpath.mjs [--markers] source.srt target.srt [target-delay-ms] [tolerance-ms]'
function read(p) {
  if (statSync(p).size>8000000) throw Error('file exceeds 8 MB')
  return new TextDecoder('utf-8',{fatal:true}).decode(readFileSync(p))
}
try {
  const sheet=process.argv[2]==='--markers'
  const args=process.argv.slice(sheet?3:2)
  const [source,target,delay='0',tolerance='250']=args
  if (!source||!target||args.length>4||!/^[-+]?\d{1,6}$/.test(delay)||!/^\d{1,5}$/.test(tolerance)) throw Error(usage)
  const result=JSON.parse(audit(read(source),read(target),Number(delay),Number(tolerance)))
  result.tolerance_ms=Number(tolerance)
  if(sheet) {
    if(result.errors.length)console.error(JSON.stringify(result.errors))
    else process.stdout.write(reviewSheet(result))
  }else console.log(JSON.stringify(result,null,2))
  if (result.errors.length>0)process.exitCode=2
} catch(err){console.error(err.message);process.exitCode=2}
