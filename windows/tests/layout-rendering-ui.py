"""Paint and font-metric regressions from the reported Windows recording."""
import os
from pathlib import Path
from playwright.sync_api import sync_playwright

out=Path(os.environ.get('AFTERGLOW_TEST_OUTPUT','output/layout-rendering'))
out.mkdir(parents=True,exist_ok=True)
with sync_playwright() as p:
    browser=p.chromium.launch()
    page=browser.new_page(viewport={'width':1600,'height':900})
    page.goto('http://127.0.0.1:1420/?platform=windows')
    page.wait_for_load_state('networkidle')
    page.evaluate('''async () => {
      await document.fonts.ready;
      const {renderer}=await import('/src/render.js');
      const {defaults}=await import('/src/domain.js');
      const host=document.createElement('div');host.style.cssText='position:fixed;inset:0;z-index:999;background:#09090b';
      const canvas=document.createElement('canvas'),graph=document.createElement('div'),clock=document.createElement('div');
      canvas.style.cssText='width:100%;height:100%';graph.className='graph';graph.style.inset='0';
      host.append(canvas,graph,clock);document.body.append(host);
      const visual=renderer(canvas,graph,clock);
      const state={settings:{...defaults,color:'#eeeeee',clock:false},line:{words:[],active:0,index:0,pageStart:0,layoutSeed:31,patternOccurrence:0,songOpening:'Fixture',exact:true},playing:false,audio:{level:0},track:{title:'Fixture'}};
      let now=1000;
      window.fixture={graph,host,state,draw(mode,words,active,width,height,font=38,playing=false){
        host.style.width=width+'px';host.style.height=height+'px';
        state.settings.lyricLayout=mode;state.settings.fontSize=font;
        state.line.words=words;state.line.active=active;state.playing=playing;
        visual.draw(now+=100,state);
      },bounds(){return [...graph.querySelectorAll('.ag-graph-node>text')].map(n=>{const b=n.getBBox();return {text:n.textContent,x:b.x,y:b.y,width:b.width,height:b.height};});},
      async raster(svg){
        const clone=svg.cloneNode(true),box=svg.getBoundingClientRect();
        clone.setAttribute('width',box.width);clone.setAttribute('height',box.height);clone.style.color='#eee';
        const font=await fetch('/fonts/manrope.woff2').then(r=>r.arrayBuffer());
        let bytes='';for(const value of new Uint8Array(font))bytes+=String.fromCharCode(value);
        const style=document.createElementNS('http://www.w3.org/2000/svg','style');style.textContent=`@font-face{font-family:Manrope;src:url(data:font/woff2;base64,${btoa(bytes)})}`;clone.prepend(style);
        const url=URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(clone)],{type:'image/svg+xml'}));
        const image=new Image();await new Promise((resolve,reject)=>{image.onload=resolve;image.onerror=reject;image.src=url});
        const c=document.createElement('canvas');c.width=box.width;c.height=box.height;const ctx=c.getContext('2d');ctx.drawImage(image,0,0);URL.revokeObjectURL(url);return ctx;
      }};
    }''')
    words=['They','all','said','it','would','fade,','but','again','and','again']
    # Real glyph bounds, with every word highlighted, at large user-selected size.
    for mode in ['random','constellation']:
        for width,height in [(1532,775),(1000,500),(640,300),(420,800),(256,102)]:
            for active in range(len(words)):
                page.evaluate('(a)=>fixture.draw(...a)',[mode,words,active,width,height,60])
                boxes=page.evaluate('fixture.bounds()')
                view_height=page.evaluate('fixture.graph.querySelector("svg").viewBox.baseVal.height')
                for i,a in enumerate(boxes):
                    assert a['x']>=-1 and a['x']+a['width']<=1001 and a['y']>=-1 and a['y']+a['height']<=view_height+1,(mode,width,a)
                    for b in boxes[i+1:]:
                        assert not (a['x']<b['x']+b['width'] and a['x']+a['width']>b['x'] and a['y']<b['y']+b['height'] and a['y']+a['height']>b['y']),(mode,width,a,b)
                assert page.evaluate('fixture.graph.querySelectorAll("text[textLength]").length')==0,'Glyphs must scale uniformly'
        page.evaluate('(a)=>fixture.draw(...a)',[mode,words,4,1532,775])
        page.screenshot(path=str(out/f'{mode}-fixed.png'))

    # The reached path physically ends at the active star at every zoom/scale.
    for width,height in [(500,250),(1000,500),(2000,1000)]:
        page.evaluate('(a)=>fixture.draw(...a)',['constellation',['One','two','three','four'],1,width,height])
        result=page.evaluate('''() => {
          const trail=fixture.graph.querySelector('.constellation-trail'),guide=fixture.graph.querySelector('.constellation-guide');
          const end=trail.getPointAtLength(trail.getTotalLength()),tip=fixture.graph.querySelector('.constellation-tip').transform.baseVal.consolidate().matrix;
          return {distance:Math.hypot(end.x-tip.e,end.y-tip.f),reached:trail.getTotalLength(),total:guide.getTotalLength(),dash:trail.getAttribute('stroke-dasharray')};
        }''')
        assert result['distance']<.01 and result['reached']<result['total']*.8 and result['dash'] is None,result
    # Inspect actual painted future/reached strokes, rather than only SVG attributes.
    paint=page.evaluate('''async () => {
      const svg=fixture.graph.querySelector('svg'),ctx=await fixture.raster(svg),guide=svg.querySelector('.constellation-guide');
      const commands=[...guide.getAttribute('d').matchAll(/[ML]([\\d.e+-]+) ([\\d.e+-]+)/g)].map(m=>({x:+m[1],y:+m[2]}));
      const box=svg.getBoundingClientRect(),scale=box.width/1000;
      const sample=(a,b)=>{const x=Math.round((a.x+b.x)/2*scale),y=Math.round((a.y+b.y)/2*scale);let max=0;for(let dy=-2;dy<=2;dy++)for(let dx=-2;dx<=2;dx++)max=Math.max(max,ctx.getImageData(x+dx,y+dy,1,1).data[3]);return max;};
      return {reached:sample(commands[0],commands[1]),future:sample(commands[2],commands[3])};
    }''')
    assert paint['reached']>paint['future']*2,paint
    # Trail and tip share the same interpolated endpoint throughout animation.
    page.evaluate('(a)=>fixture.draw(...a)',['constellation',['One','two','three','four'],1,1000,500,38,True])
    page.evaluate('(a)=>fixture.draw(...a)',['constellation',['One','two','three','four'],2,1000,500,38,True])
    for t in [0,.045,.09,.135,.181]:
        result=page.evaluate('''t=>{
          const svg=fixture.graph.querySelector('svg');svg.pauseAnimations();svg.setCurrentTime(t);
          const trail=svg.querySelector('.constellation-trail'),tip=svg.querySelector('.constellation-tip').transform.animVal.getItem(0).matrix,end=trail.getPointAtLength(trail.getTotalLength());
          return Math.hypot(end.x-tip.e,end.y-tip.f);
        }''',t)
        assert result<.05,(t,result)
    page.evaluate('fixture.state.settings.motion=false')
    page.evaluate('(a)=>fixture.draw(...a)',['constellation',['One','two','three','four'],3,1000,500,38,True])
    assert page.evaluate('fixture.graph.querySelectorAll("animate,animateTransform").length')==0
    # A height-only resize and motion preference change must rebuild the graph.
    page.evaluate('(a)=>fixture.draw(...a)',['random',words,0,1000,500])
    before=page.evaluate('fixture.graph.innerHTML')
    page.evaluate('(a)=>fixture.draw(...a)',['random',words,0,1000,650])
    assert page.evaluate('fixture.graph.innerHTML')!=before
    browser.close()
print('PASS painted trace at 3 scales, synchronized animation, measured glyph bounds, no overlapping labels/stretching, and height-only resize')
