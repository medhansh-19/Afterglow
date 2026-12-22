"""Mac layout selector, persistence, and real browser SVG trace playback."""
import os
from pathlib import Path
from playwright.sync_api import sync_playwright, expect

out = Path(os.environ.get('AFTERGLOW_TEST_OUTPUT', 'output/layout-ui'))
out.mkdir(parents=True, exist_ok=True)
with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page(viewport={'width': 1200, 'height': 800}, reduced_motion='reduce')
    errors = []
    page.on('pageerror', lambda error: errors.append(str(error)))
    page.goto('http://127.0.0.1:1420/?platform=windows')
    page.locator('#demo').click()
    page.locator('#seek').fill('3')
    page.locator('#seek').dispatch_event('change')
    page.evaluate('document.activeElement.blur()')
    page.keyboard.press('Space')
    page.locator('#controls').click()
    for mode in ['classic', 'random', 'constellation']:
        # The visible segmented labels operate native, keyboard-accessible radios.
        page.locator(f'.lyric-layout-choice:has(input[value="{mode}"]) span').click()
        expect(page.locator('#graph')).to_have_attribute('data-layout', mode)
        expect(page.locator('#preview-graph')).to_have_attribute('data-layout', mode)
        expect(page.locator(f'input[value="{mode}"]')).to_be_checked()
        if mode == 'constellation':
            expect(page.locator('[data-setting="marker"]')).to_have_count(0)
            expect(page.locator('#graph .constellation-tip')).to_have_count(1)
            assert page.locator('#graph .constellation-star').count() == page.locator('#graph .ag-graph-node').count()
        for width, height in [(1200,800),(832,762)]:
            page.set_viewport_size({'width':width,'height':height})
            assert page.locator('#panel-body').evaluate('e=>e.scrollHeight<=e.clientHeight+1')
        page.screenshot(path=str(out / f'{mode}.png'))
        page.set_viewport_size({'width':1200,'height':800})
    # Native radio arrows keep focus after the panel rebuilds.
    page.keyboard.press('ArrowLeft')
    expect(page.locator('input[value="random"]')).to_be_checked()
    expect(page.locator('input[value="random"]')).to_be_focused()
    page.wait_for_function("JSON.parse(localStorage.getItem('afterglow-linux-preview') || '{}').settings?.lyricLayout === 'random'")
    page.reload()
    expect(page.locator('#panel')).not_to_be_visible()
    page.locator('#controls').click()
    expect(page.locator('input[value="random"]')).to_be_checked()

    # Drive the production renderer with explicit timing to test transitions,
    # lyric gaps, seeks, pause and reduced motion without relying on wall time.
    page.emulate_media(reduced_motion='no-preference')
    awaitable = r'''async () => {
      const {renderer} = await import('/src/render.js');
      const {defaults} = await import('/src/domain.js');
      const host = document.createElement('div');
      host.style.cssText='position:fixed;inset:0;pointer-events:none';
      const canvas=document.createElement('canvas'), graph=document.createElement('div'),clock=document.createElement('div');
      canvas.style.cssText=graph.style.cssText='width:1000px;height:500px';
      host.append(canvas,graph,clock);document.body.append(host);
      const visual=renderer(canvas,graph,clock);
      const state={settings:{...defaults,color:'#22ccaa',clock:false,lyricLayout:'constellation'},
        line:{words:['One','two','three','four'],active:0,index:0,pageStart:0,layoutSeed:0,patternOccurrence:0,songOpening:'One two three four',exact:true},
        playing:true,audio:{level:0},track:{title:'Fixture',artist:'Test'},beatEnabled:false};
      let time=1000;
      window.layoutFixture={draw(active,playing=true){state.line.active=active;state.playing=playing;visual.draw(time+=100,state);
        return {tip:graph.querySelector('.constellation-tip')?.dataset.traceIndex, animations:graph.querySelectorAll('.constellation-trace animate,.constellation-trace animateTransform').length,
          points:[...graph.querySelectorAll('.ag-graph-node>text')].map(n=>[n.textContent,n.getAttribute('x'),n.getAttribute('y')])};},
        mode(mode){state.settings.lyricLayout=mode;},dispose(){visual.dispose();host.remove();}};
      return layoutFixture.draw(0);
    }'''
    assert page.evaluate(awaitable)['animations'] == 0
    transition = page.evaluate('layoutFixture.draw(1)')
    assert transition['tip'] == '1' and transition['animations'] == 2
    gap = page.evaluate('layoutFixture.draw(-1)')
    assert gap['tip'] == '1' and gap['animations'] == 0
    assert page.evaluate('layoutFixture.draw(3)')['animations'] == 0
    assert page.evaluate('layoutFixture.draw(2,false)')['animations'] == 0
    page.emulate_media(reduced_motion='reduce')
    assert page.evaluate('layoutFixture.draw(3)')['animations'] == 0
    page.evaluate("layoutFixture.mode('random')")
    before=page.evaluate('layoutFixture.draw(0)')['points']
    assert page.evaluate('layoutFixture.draw(3)')['points'] == before
    assert page.evaluate('layoutFixture.draw(0,false)')['points'] == before
    page.evaluate('layoutFixture.dispose()')
    assert not errors, errors
    browser.close()
print('PASS three layout selectors, keyboard, persistence, compact fit, SVG trace, gaps, seeks, pause, reduced motion and stable Random')
