// A small review sheet: never include filenames, SRT text or user labels.
export function reviewSheet(report) {
  if(report.errors.length)throw Error('Cannot export a partial review')
  const columns=['reason','source_id','source_id_2','target_id','target_id_2',
    'source_start_ms','target_start_ms','target_delay_ms','start_delta_ms','end_delta_ms']
  const lines=[columns.join('\t')]
  const source=new Map(report.source.map(cue=>[cue.id,cue.start]))
  const target=new Map(report.target.map(cue=>[cue.id,cue.start]))
  for(const p of report.pairs) {
    if(!p.review)continue
    const [a,b]=p.left,[c,d]=p.right
    const reason=p.kind==='one_to_one'?'time_shift':p.kind
    if(!['time_shift','split','join','source_only','target_only'].includes(reason))throw Error('Unknown pair kind')
    const numbers=[a,b,c,d,source.get(a),target.get(c),report.offset_ms,p.start_delta_ms,p.end_delta_ms]
    if(numbers.some(n=>n!=null&&!Number.isSafeInteger(n)))throw Error('Expected numeric fields')
    lines.push([reason,...numbers].join('\t'))
  }
  return lines.join('\r\n')+'\r\n'
}
