import 'dart:convert';
import 'dart:typed_data';

class DesignDocumentCache {
  DesignDocumentCache({required this.loadStyle, required this.loadFont});

  final Future<String> Function(String) loadStyle;
  final Future<ByteData> Function(String) loadFont;
  Future<String>? _document;

  Future<String> load() => _document ??= _build();

  Future<String> _build() async {
    const files = ['tokens', 'device', 'components', 'parts', 'glass'];
    final styles = await Future.wait([
      for (final file in files) loadStyle('assets/design_styles/$file.css'),
    ]);
    const fontFiles = [
      ('Noto Sans SC', 'NotoSansSC-UI.ttf', 400),
      ('Noto Serif SC', 'NotoSerifSC-UI.ttf', 700),
      ('Archivo', 'Archivo-400.ttf', 400),
      ('Archivo', 'Archivo-500.ttf', 500),
      ('Archivo', 'Archivo-600.ttf', 600),
      ('Archivo', 'Archivo-800.ttf', 800),
    ];
    final fonts = await Future.wait([
      for (final (family, file, weight) in fontFiles)
        loadFont('assets/fonts/$file').then((data) {
          final bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
          return '@font-face{font-family:"$family";font-weight:$weight;src:url(data:font/ttf;base64,${base64Encode(bytes)}) format("truetype")}';
        }),
    ]);
    return buildDesignDocument(styles: styles, fonts: fonts);
  }
}

String buildDesignDocument({
  required List<String> styles,
  required List<String> fonts,
}) =>
    '''
<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>${styles.join('\n')}\n${fonts.join('\n')}
html,body{width:100%;height:100%;margin:0}
body{font-size:13px;line-height:1.45}
body.device[data-d],body.device{width:100%;height:100%;border:0;border-radius:0;box-shadow:none}
button{font-family:inherit}
img.cover-photo{width:100%;height:100%;object-fit:cover;display:block}
.pane{width:100%}.pane .content{width:100%}
.pane .content.readable{max-width:760px;align-self:center}
.pn-cur.readonly{cursor:default;background:transparent}
.daycard .cover-score{position:absolute;z-index:2;left:8px;bottom:36px;padding:3px 6px;color:var(--on-surface);background:var(--surface);border-radius:var(--chip-radius)}
.cover-tint{position:absolute;inset:0;background:var(--c-base);opacity:var(--emo-veil);pointer-events:none}
.dc-art.photo{overflow:hidden}
.empty .em-acts{display:flex;justify-content:center}
[role=button]:focus-visible,button:focus-visible{outline:2px solid var(--primary);outline-offset:2px}
.wall button.dc-go{font-family:inherit}
.chart .cl-line.s4{stroke:var(--on-surface-var);stroke-dasharray:5 2 1 2}
.chart .cl-hit{fill:transparent;cursor:pointer}
.yearcard[role=button]{cursor:pointer}
.hl-cover>img{position:absolute;inset:0}
.heat .pend{border-style:dashed}
.heat button.cell{color:#1d2430}.heat button.cell.pend{color:var(--on-surface)}
.heat-legend button{cursor:pointer}
.pref-toolbar{display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap}
.pref-toolbar .iconbtn{display:inline-grid}
.search input{flex:1;min-width:0;padding:0;border:0;background:none;color:var(--on-surface);font:inherit}
.search input::placeholder{color:var(--on-surface-var);opacity:1}
.search:focus-within{outline:2px solid var(--primary);outline-offset:1px}
.search input:focus{outline:0}
.pref-content{padding-bottom:70px}
button.item,button.radio,button.swrow{width:100%;text-align:left;color:inherit;font:inherit}
button.item .it-ttl b{font:600 13px var(--font-body)}
button.swrow{border:0;background:transparent;cursor:pointer}
.seg-field>button{flex:1;padding:9px 4px;font-size:11.5px;cursor:pointer;border:0;border-right:1px solid var(--outline-var);color:var(--on-surface-var);background:transparent}
.seg-field>button:last-child{border-right:0}
.seg-field>button.on{background:var(--primary-con);color:var(--on-primary-con);font-weight:600}
.filter-tally{font-size:11px;color:var(--on-surface-var)}
.content>.list,.content>.wall{flex:0 0 auto}
.msgs p{margin:0}.bub,.q-tx{overflow-wrap:anywhere;white-space:pre-wrap}
.foldhead{width:100%;text-align:left}.bar-fill{display:block}
.st{font-family:inherit}.content>.mb-wx{align-self:flex-start}
#page-overlays,#page-sidebar,#page-nav{display:contents}
#page-rail,#page-context{display:none}
@media(min-width:768px){#page-nav{display:none}#page-rail{display:contents}#page-context:not(:empty){display:flex}#page-context .wall{grid-template-columns:repeat(2,minmax(0,1fr))}}
.sheet-row,.dialog button,.menu-row{font-family:inherit}
.formfoot{width:100%}
textarea.input,input.input,select.input{width:100%;font-family:inherit}
textarea.input{display:block;resize:vertical}
.field .counter{align-self:flex-end;color:var(--on-surface-var);font-size:10px}
.field2>*,.field3>*{min-width:0}
.starsin button.sr{border:0;background:transparent;padding:3px;cursor:pointer;font-size:18px}
.device:has(.scrim) .daycard.sel{z-index:41}
@media(min-width:760px){.wall{grid-template-columns:repeat(3,minmax(0,1fr))}}
@media(min-width:1040px){.wall{grid-template-columns:repeat(4,minmax(0,1fr))}}
@media(max-width:400px){.pref-toolbar .btn{padding-left:10px;padding-right:10px}}
</style></head><body class="device" data-d="phone"><div class="app"><div id="page-rail"></div><aside id="page-context" class="pane pane-master" inert aria-hidden="true"></aside><main id="page-pane" class="pane"></main><div id="page-sidebar"></div></div><div id="page-nav"></div><div id="page-overlays"></div>
<script>
let pageId='', held=false, holdTimer=null, downX=0, downY=0, composing=false;
const send=(type,id,value)=>LingLing.postMessage(JSON.stringify({type,id,value}));
const target=(event,selector)=>event.target instanceof Element?event.target.closest(selector):null;
const replace=(id,html,selector,keep)=>{const host=document.getElementById(id),old=selector?host.querySelector(selector):null,scroll=keep&&old?old.scrollTop:0;if(host.innerHTML!==html){host.innerHTML=html;const next=selector?host.querySelector(selector):null;if(next)next.scrollTop=scroll;}};
window.renderLingLing=(data)=>{
  const active=document.activeElement,focusId=active?.id||'',start=active?.selectionStart,end=active?.selectionEnd;
  const liveValue=active?.matches('input,textarea')?active.value:null;
  const oldAnchor=document.querySelector('#page-overlays [data-anchor-id]')?.dataset.anchorId;
  const opening=!document.getElementById('page-overlays').innerHTML&&!!data.overlay;
  document.documentElement.dataset.theme=data.theme;document.body.dataset.d=data.device;
  replace('page-rail',data.rail,'',true);replace('page-nav',data.nav,'',true);
  replace('page-pane',data.html,'.content',pageId===data.id);
  replace('page-sidebar',data.sidebar,'.sp-body',true);
  replace('page-context',data.context,'.content',true);
  replace('page-overlays',data.overlay,'.sheet-body, .menu-rows',true);
  document.querySelectorAll('.daycard.sel').forEach(card=>card.classList.remove('sel'));
  const selectedAnchor=document.querySelector('#page-overlays [data-anchor-id]')?.dataset.anchorId;
  document.getElementById(selectedAnchor)?.classList.add('sel');
  document.getElementById('page-pane').classList.toggle('pane-detail',!!data.context);
  for(const id of ['page-pane','page-sidebar','page-nav','page-rail'])document.getElementById(id).toggleAttribute('inert',!!data.overlay);
  if(opening)document.querySelector('#page-overlays [role="dialog"],#page-overlays [role="alertdialog"]')?.focus();
  else if(focusId&&pageId===data.id){const next=document.getElementById(focusId);if(next&&next!==active){if(liveValue!=null&&next.matches('input,textarea'))next.value=liveValue;next.focus({preventScroll:true});if(start!=null&&end!=null&&next.setSelectionRange)next.setSelectionRange(start,end);}}
  else if(!data.overlay&&oldAnchor)document.getElementById(oldAnchor)?.focus({preventScroll:true});
  const menu=document.querySelector('#page-overlays .menu[data-anchor-id]');
  if(menu){const anchor=document.getElementById(menu.dataset.anchorId)?.getBoundingClientRect(),box=menu.getBoundingClientRect(),gap=8,w=innerWidth,h=innerHeight,below=(menu.dataset.placement||'').startsWith('below');let x=anchor?(below?anchor.left:(anchor.right+box.width+gap<=w?anchor.right+gap:anchor.left-box.width-gap)):w-box.width-gap;let y=anchor?(below?(anchor.bottom+box.height+gap<=h?anchor.bottom+gap:anchor.top-box.height-gap):anchor.top):gap;menu.style.setProperty('--mx',Math.max(gap,Math.min(x,w-box.width-gap))+'px');menu.style.setProperty('--my',Math.max(gap,Math.min(y,h-box.height-gap))+'px');}
  if(data.focusId&&pageId!==data.id)document.getElementById(data.focusId)?.scrollIntoView();pageId=data.id;
};
document.addEventListener('click',e=>{flushInput();const nav=target(e,'[data-destination]');if(nav){send('destination',nav.dataset.destination);return}const item=target(e,'[data-action]');if(item&&!held)send('action',item.dataset.action);held=false});
document.addEventListener('contextmenu',e=>{const item=target(e,'[data-hold]');if(item){e.preventDefault();clearTimeout(holdTimer);if(!held)send('hold',item.dataset.hold);held=true}});
document.addEventListener('pointerdown',e=>{clearTimeout(holdTimer);held=false;const item=target(e,'[data-hold]');if(e.button!==0||!item||target(e,'button'))return;downX=e.clientX;downY=e.clientY;holdTimer=setTimeout(()=>{held=true;send('hold',item.dataset.hold)},520)});
document.addEventListener('pointermove',e=>{if(Math.abs(e.clientX-downX)+Math.abs(e.clientY-downY)>12)clearTimeout(holdTimer)});
for(const name of ['pointerup','pointercancel','dragstart'])document.addEventListener(name,()=>clearTimeout(holdTimer));
let inputTimer=null,pendingInput=null;
const flushInput=()=>{clearTimeout(inputTimer);inputTimer=null;if(pendingInput){send('input',pendingInput.dataset.input,pendingInput.value);pendingInput=null}};
const queueInput=e=>{const item=target(e,'[data-input]');if(!item||composing)return;pendingInput=item;clearTimeout(inputTimer);inputTimer=setTimeout(flushInput,450)};
document.addEventListener('input',e=>{if(!target(e,'select[data-input]'))queueInput(e)});
document.addEventListener('change',e=>{if(target(e,'select[data-input]')){const item=target(e,'[data-input]');if(item)send('input',item.dataset.input,item.value)}});
document.addEventListener('focusout',flushInput);
document.addEventListener('compositionstart',()=>composing=true);
document.addEventListener('compositionend',e=>{composing=false;queueInput(e)});
document.addEventListener('keydown',e=>{if(e.key==='Escape'){send('dismiss');e.preventDefault()}else if(e.key==='Enter'||e.key===' '){const item=target(e,'[role="button"][data-action]');if(item&&!target(e,'button')){send('action',item.dataset.action);e.preventDefault()}}});
send('ready');
</script></body></html>''';
