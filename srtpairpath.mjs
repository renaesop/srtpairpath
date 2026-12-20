#!/usr/bin/env node
import { readFileSync,statSync } from 'node:fs'
import { audit } from './_build/js/release/build/srtpairpath.js'
const usage='node srtpairpath.mjs source.srt target.srt [target-delay-ms] [tolerance-ms]'
function read(p) {
  if (statSync(p).size>8000000) throw Error('file exceeds 8 MB')
  return new TextDecoder('utf-8',{fatal:true}).decode(readFileSync(p))
}
try {
  const [source,target,delay='0',tolerance='250']=process.argv.slice(2)
  if (!source||!target||process.argv.length>6||!/^[-+]?\d{1,6}$/.test(delay)||!/^\d{1,5}$/.test(tolerance)) throw Error(usage)
  const result=JSON.parse(audit(read(source),read(target),Number(delay),Number(tolerance)))
  result.tolerance_ms=Number(tolerance)
  console.log(JSON.stringify(result,null,2))
  if (result.errors.length>0)process.exitCode=2
} catch(err){console.error(err.message);process.exitCode=2}
