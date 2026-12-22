"""Windows capture/setup regression checks with a mocked native boundary."""
import json, os
from pathlib import Path
from playwright.sync_api import sync_playwright, expect
root=Path(__file__).resolve().parents[2]
out=Path(os.environ.get('AFTERGLOW_TEST_OUTPUT',str(root/'output/simple-audio-tests')));out.mkdir(parents=True,exist_ok=True)
lyrics=json.loads((root/'linux/src/demo.json').read_text())
mock=r'''(lyrics)=>{
 let id=0;const callbacks={},listeners={};
 const seq=Number(localStorage.getItem('audio-load-seq')||0)+1;localStorage.setItem('audio-load-seq',seq);
 window.fixture={calls:[],playing:true,title:'Test track',fail:false,duplicate:false,seq,
 emit(name,payload){for(const cb of listeners[name]||[])callbacks[cb]({event:name,payload});},
 streams(){return [{index:seq*1000+101,name:'Spotify',binary:'Spotify.exe'},{index:seq*1000+202,name:'Other player',binary:'other.exe'},...(this.duplicate?[{index:seq*1000+303,name:'Spotify second process',binary:'Spotify.exe'}]:[])];}};
 window.__TAURI_INTERNALS__={transformCallback(cb){callbacks[++id]=cb;return id;},unregisterCallback(cb){delete callbacks[cb];},async invoke(command,args={}){
 fixture.calls.push({command,args});
 switch(command){
 case 'plugin:event|listen':(listeners[args.event]||=[]).push(args.handler);return ++id;
 case 'plugin:event|unlisten':return;
 case 'load_library':return JSON.parse(localStorage.getItem('audio-library')||'{}');
 case 'save_library':localStorage.setItem('audio-library',JSON.stringify(args.library));return;
 case 'players':return [{bus:'spotify',identity:'Spotify',title:fixture.title,artist:'Test artist',album:'Test album',duration:120,position:3,rate:1,playing:fixture.playing,canSeek:true}];
 case 'transport':if(args.action==='toggle')fixture.playing=!fixture.playing;return;
 case 'lyrics':return lyrics;
 case 'artwork':return null;
 case 'ui_ready':return null;
 case 'audio_streams':return fixture.streams();
 case 'audio_start':if(fixture.fail)throw Error('Audio unavailable. Try again.');return;
 case 'audio_stop':if(fixture.delayStop)await new Promise(r=>setTimeout(r,250));return;
 case 'client_error':return;
 }throw Error('Unexpected command: '+command);
 }};
}'''
with sync_playwright() as p:
 browser=p.chromium.launch();page=browser.new_page(viewport={'width':1200,'height':800},reduced_motion='reduce')
 errors=[];page.on('pageerror',lambda err:errors.append(str(err)))
 page.add_init_script('('+mock+')('+json.dumps(lyrics)+')')
 page.goto('http://127.0.0.1:1420/?platform=windows');page.wait_for_load_state('networkidle')
 expect(page.locator('#title')).to_have_text('Test track')
 count=lambda cmd:page.evaluate('(cmd)=>fixture.calls.filter(c=>c.command===cmd).length',cmd)
 page.locator('#controls').click()
 expect(page.locator('#panel > .tabs')).not_to_be_visible()
 page.locator('#beat-sync').check()
 expect(page.locator('#utility-panel')).to_be_visible()
 expect(page.locator('#utility-title')).to_have_text('Beat sync')
 page.wait_for_function('JSON.parse(localStorage.getItem("audio-library")||"{}").audioSources?.spotify==="spotify.exe"')
 page.screenshot(path=str(out/'beat-setup.png'))
 expect(page.locator('#configure-audio')).to_have_count(0)
 page.locator('[data-audio-binary="other.exe"]').click()
 page.wait_for_function('JSON.parse(localStorage.getItem("audio-library")).audioSources.spotify==="other.exe"')
 old_index=page.evaluate('fixture.calls.filter(c=>c.command==="audio_start").at(-1).args.index')
 page.locator('#done-utility').click()
 expect(page.locator('#utility-panel')).not_to_be_visible()
 page.locator('#beat-sync').uncheck();page.locator('#beat-sync').check()
 expect(page.locator('#utility-panel')).not_to_be_visible()
 expect(page.locator('#appearance-beat-state')).to_contain_text('Waiting')
 starts,stops=count('audio_start'),count('audio_stop')
 page.locator('#appearance-collections').click();expect(page.locator('#utility-title')).to_have_text('Save to a collection')
 page.screenshot(path=str(out/'collections-sheet.png'))
 page.locator('#done-utility').click();page.locator('#appearance-help').click();page.locator('#done-utility').click()
 assert count('audio_stop')==stops,'Glass sheets stopped live capture'
 page.get_by_role('button',name='Choose color',exact=True).click();page.locator('#custom-color-button').click()
 page.locator('[data-setting="tint"]').fill('#22ccaa');page.keyboard.press('Escape')
 first=page.locator('#panel').evaluate('el=>el.style.getPropertyValue("--glass-2")')
 page.locator('#custom-color-button').click();page.locator('[data-setting="tint"]').fill('#ff0000');page.keyboard.press('Escape')
 page.wait_for_timeout(150);assert page.locator('#panel').evaluate('el=>el.style.getPropertyValue("--glass-2")')!=first
 for width,height in [(1200,800),(832,762)]:
  page.set_viewport_size({'width':width,'height':height})
  assert page.locator('#panel-body').evaluate('el=>el.scrollHeight<=el.clientHeight+1'),'Primary Appearance scrolls'
  page.screenshot(path=str(out/f'appearance-{width}.png'))
 page.set_viewport_size({'width':1200,'height':800});page.locator('#done-panel').click()
 page.evaluate('document.activeElement.blur()');page.keyboard.press('Space')
 expect(page.locator('#play')).to_have_attribute('aria-label','Play');assert count('audio_stop')>stops
 page.evaluate('document.activeElement.blur()');page.keyboard.press('Space')
 expect(page.locator('#beat-state')).to_contain_text('Waiting');assert count('audio_start')>starts
 page.reload();page.wait_for_load_state('networkidle');page.locator('#controls').click();page.locator('#beat-sync').check()
 expect(page.locator('#utility-panel')).not_to_be_visible()
 page.wait_for_function('fixture.calls.some(c=>c.command==="audio_start")')
 new_index=page.evaluate('fixture.calls.filter(c=>c.command==="audio_start").at(-1).args.index')
 assert new_index!=old_index and new_index==page.evaluate('fixture.seq*1000+202'),'Remembered setup reused a stale process index'
 # Explicit source changes remain available in Help, without a permanent setup button.
 page.locator('#appearance-help').click();page.locator('[data-tab="audio"]').last.click()
 page.locator('[data-audio-binary="Spotify.exe"]').click();page.locator('#done-utility').click()
 page.locator('#beat-sync').uncheck();page.evaluate('fixture.duplicate=true');before=count('audio_start');page.locator('#beat-sync').check()
 expect(page.locator('#utility-panel')).to_be_visible();assert count('audio_start')==before,'Guessed between duplicate processes'
 if page.locator('#notice').is_visible():page.locator('#dismiss-notice').click()
 page.locator('[data-audio-binary="Spotify.exe"]').first.click()
 page.evaluate('fixture.delayStop=true');page.locator('[data-audio-binary="other.exe"]').click()
 page.wait_for_function('fixture.calls.filter(c=>c.command==="audio_start").at(-1).args.index===fixture.seq*1000+202')
 ordered=page.evaluate('fixture.calls.filter(c=>["audio_start","audio_stop"].includes(c.command)).slice(-2)')
 assert [c['command'] for c in ordered]==['audio_stop','audio_start'],'New source started before the old capture stopped'
 page.evaluate('fixture.delayStop=false');page.locator('[data-audio-binary="Spotify.exe"]').first.click()
 page.evaluate('fixture.fail=true');page.locator('[data-audio-binary="other.exe"]').click()
 expect(page.locator('#notice')).to_contain_text('Audio unavailable')
 page.locator('#dismiss-notice').click();page.evaluate('fixture.fail=false');page.locator('[data-audio-binary="other.exe"]').click()
 expect(page.locator('#audio-guide-status')).to_contain_text('Waiting')
 page.evaluate('fixture.emit("audio-frame",{level:0.2,bands:Array(32).fill(0.2)})')
 expect(page.locator('#audio-guide-status')).to_contain_text('Listening')
 assert not errors,errors
 (out/'report.json').write_text(json.dumps({'passed':True,'nativeBoundary':'mocked','errors':errors,'rememberedAcrossReload':True},indent=2))
 print('PASS first-toggle glass guide, remembered source/relaunch with new PID, no repeated setup, safe ambiguity handling, error/retry, capture in sheets and no-scroll Appearance')
 browser.close()
