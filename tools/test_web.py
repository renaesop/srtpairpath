from pathlib import Path
import json, os, subprocess, tempfile
from playwright.sync_api import sync_playwright,expect
project=Path(__file__).resolve().parents[1]
os.chdir(project)
tmp=tempfile.TemporaryDirectory()
here=Path(os.environ.get('CHECK_OUTPUT',tmp.name)).resolve()
here.mkdir(parents=True,exist_ok=True)
for ext,flags in [('tsv',['--markers']),('json',[])]:
    (here/f'harbor.{ext}').write_bytes(subprocess.check_output(
      ['node','srtpairpath.mjs',*flags,'examples/harbor.en.srt','examples/harbor.zh.srt']))
html=Path('dist/srtpairpath.html').resolve()
checks=[]
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path=os.environ.get('CHROME_BIN'))
 try:
  for w in [390,1280]:
    p=b.new_page(viewport={'width':w,'height':920})
    p.set_default_timeout(4500)
    errors=[]; net=[]
    p.on('pageerror',lambda e:errors.append(str(e)))
    p.on('request',lambda r:net.append(r.url) if r.url.startswith('http') else None)
    p.goto(html.as_uri())
    print(w,'errors',errors[:2],p.locator('#counts').inner_text(),flush=True)
    assert p.locator('#lines .line:not(.head)').count()==5
    assert p.evaluate('document.documentElement.scrollWidth<=innerWidth')
    p.screenshot(path=here/f'web-{w}.png',full_page=True)
    with p.expect_download() as event:p.click('#download')
    report=json.loads(event.value.path().read_text())
    assert report==json.loads((here/'harbor.json').read_text())
    with p.expect_download() as event:p.click('#sheet')
    assert event.value.path().read_bytes()==(here/'harbor.tsv').read_bytes()
    assert p.is_hidden('#offer')
    p.click('#warnings');assert p.locator('#lines .line:not(.head)').count()==4
    p.fill('#limit','500')
    expect(p.locator('#counts')).to_contain_text('3 组')
    def upload(key,data):
      p.locator('#'+key).set_input_files({'name':'manual.srt','mimeType':'text/plain','buffer':data})
    upload('A',b'1\n00:00:00,100 --> 00:00:00,100\nhello')
    expect(p.locator('#error')).to_contain_text('第 2 行')
    assert p.is_disabled('#download') and p.is_disabled('#sheet')
    upload('B',b'\xff');p.click('#reset')
    assert p.locator('#lines .line:not(.head)').count()==5
    cue=b'1\n00:00:00,200 --> 00:00:01,500\n<b>road</b>\n'
    upload('A',cue);upload('B',cue)
    expect(p.locator('#counts')).to_contain_text('0 组')
    assert '<b>road</b>' in p.locator('#lines').inner_text() and p.locator('#lines b').count()==0
    def shifted(ms):
      return '\n\n'.join(str(i+1)+'\n00:00:0'+str(i*2)+','+str(ms)+' --> 00:00:0'+str(i*2+1)+','+str(ms+i*50)+'\nrow' for i in range(3)).encode()
    upload('A',shifted(100)); upload('B',shifted(550))
    expect(p.locator('#apply')).to_contain_text('450')
    assert p.locator('#offset').input_value()=='0'
    p.click('#apply')
    expect(p.locator('#counts')).to_contain_text('0 组')
    assert p.locator('#offset').input_value()=='450' and p.is_hidden('#offer')
    p.click('#reset')
    many='\n\n'.join([str(i)+'\n00:00:00,200 --> 00:00:01,500\nrow '+str(i) for i in range(1,64)]).encode()
    upload('A',many);upload('B',many)
    expect(p.locator('#counts')).to_contain_text('译文 63 条')
    p.click('#next');assert p.locator('#lines .line:not(.head)').count()==3
    p.click('#prev');assert p.locator('#lines .line:not(.head)').count()==60
    assert not errors and not net,(errors,net)
    checks.append(dict(width=w,noOverflow=True,networkRequests=len(net),errors=errors,reportEqualsCLI=True,tsvEqualsCLI=True,delayVerified=True,initialPairs=5,thresholdFilter=True,invalidInputBlocked=True,pagination=True,literalSubtitleText=True))
    p.close()
 finally:b.close()
(here/'web-check.json').write_text(json.dumps(checks,indent=2)+'\n')
print('pass',len(checks))
