from pathlib import Path
from base64 import b64encode
from playwright.sync_api import sync_playwright
import os
os.chdir(Path(__file__).parent)
steps = [
('billete','Madrid → Granada','El billete del AVE 02076','Una viajera lleva auriculares y no oye la megafonía. Desde el billete abre En Ruta para seguir el viaje y leer los avisos aunque pierda la cobertura móvil.','Abrir En Ruta'),
('brazatortas','Brazatortas','¿Por qué estamos parados?','El aviso de megafonía llega por el canal Bluetooth de a bordo y la viajera puede leer que el tren se ha detenido en Brazatortas por regulación de tráfico.','Consultar el retraso'),
('cordoba','Entrada a Córdoba','14 minutos de retraso','El AVE vuelve a circular a 110 km/h. Una limitación temporal de velocidad de Adif retrasa la llegada a Granada de las 10:54 a las 11:08.','Ver notificaciones'),
('antequera','Antequera-Santa Ana','Málaga, por la vía 3','El aviso y la actualización en directo aparecen en Android. Quienes van a Málaga deben cambiar de tren en Antequera-Santa Ana. La viajera sigue a Granada.','Seguir hacia Loja'),
('loja','Entrada a Loja','El retraso sube a 20 minutos','El tren circula a 90 km/h por limitaciones de la infraestructura. En Ruta permite volver a leer el aviso y consultar la nueva hora de llegada a Granada, las 11:14.','Ver llegada'),
('historial','Granada','Fin del trayecto','El tren se detiene en Granada. La viajera abre el historial y lee el aviso de fin de trayecto y el recordatorio de recoger sus pertenencias antes de bajar.','Volver al billete')]
html="""<!doctype html><html lang="es"><meta charset=utf-8><meta name="viewport" content="width=device-width, initial-scale=1"><title>TrenLink · M1 · En Ruta · AVE 02076</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#f6f5f2;color:#211b26;font-family:Arial,sans-serif}
section{display:none;align-items:center;justify-content:center;gap:8vw;min-height:100svh}section.active{display:flex}
article{width:min(42vw,550px)}header{font-weight:bold;font-size:21px}header b{color:#5b064b}small{font-size:13px;font-weight:400;color:#635b66}
nav{display:flex;margin:9vh 0 4vh}nav a{flex:1;height:4px;background:#d9d4d8;position:relative}nav a:before{content:'';position:absolute;inset:-12px 0}nav a:after{content:'';position:absolute;top:-5px;width:10px;height:10px;border:2px solid white;background:inherit;border-radius:50%}nav a:last-child{flex:0}nav a.done{background:#5b064b}
strong{color:#5b064b;letter-spacing:1.6px;text-transform:uppercase;font-size:14px}
h1{font-size:clamp(36px,4.6vw,72px);line-height:1.02;letter-spacing:-.045em;margin:20px 0}
p{font-size:clamp(18px,1.6vw,24px);line-height:1.45;color:#514953;margin:0 0 4vh}
button{border:none;background:#5b064b;color:white;border-radius:30px;font:bold 16px Arial;padding:16px 24px;cursor:pointer;margin-right:8px}button:hover{background:#66073e}button.back{background:#e5dee3;color:#421633}footer{margin-top:5vh}
aside{height:min(89vh,76vw);aspect-ratio:9/20;background:white;border-radius:4cqh;overflow:hidden;box-shadow:0 0 0 6px #211b26,0 20px 44px #29132529;container-type:size;cursor:pointer}img{width:100%;display:block}
.ticket{font-size:4cqw;padding:12cqw 5cqw;background:linear-gradient(#fff 15%,#f0f1f5 15% 50%,white 50%);height:100%;position:relative}
.ticket h2{margin-top:15cqw}.box{background:white;border:1px solid #bbb;border-radius:5cqw;padding:5cqw;line-height:1.9;font-size:4.7cqw}.ticket h3{margin-top:22cqw}.ticket span{float:right;color:#0966be}.ticket em{background:#5b064b;color:white;padding:1cqw 2cqw;border-radius:1cqw;font-style:normal}.ticket label{position:absolute;bottom:9cqw;left:5%;width:90%;background:#df171d;color:white;text-align:center;padding:4cqw;border-radius:10cqw;font-weight:bold}
@media screen and (max-width:760px){section.active{flex-direction:column;gap:24px;padding:24px 0}article{width:90%}nav{margin:24px 0}aside{height:min(75vh,180vw)}footer{margin-top:16px}button{padding:13px}p{margin-bottom:16px}}
@page{size:1280px 900px;margin:0}
@media print{*{print-color-adjust:exact}section{display:flex;break-after:page;height:900px;min-height:0}button{display:none}aside{height:790px;box-shadow:none;outline:5px solid #211b26}}
.note{font-size:16px;background:#eee3ec;border-radius:12px;padding:14px}
section:nth-of-type(4){gap:3vw}
section:nth-of-type(4) article{width:32vw}
section:nth-of-type(4) aside{height:min(84vh,62vw)}
section:nth-of-type(4) h1{font-size:3.6vw}
@media print{section:nth-of-type(4) aside{height:760px}}
@media screen and (max-width:950px){section.active{flex-direction:column;padding:25px 0;gap:28px}section:nth-of-type(4) article,article{width:90%}section:nth-of-type(4) h1{font-size:36px}section:nth-of-type(4) aside{height:min(80vh,175vw)}}
</style><body>"""
for i,(file,stage,title,body,action) in enumerate(steps):
    extra = ''
    if i==3:
        extra='<aside onclick="go(1)"><img alt="Live Activity de iOS, ejemplo independiente" src="data:image/jpeg;base64,'+b64encode(Path('../img/captura-ios-live-activity.jpg').read_bytes()).decode()+'"></aside>'
        body+='</p><p class="note"><b>Live Activity de iOS · segunda captura</b><br>Captura en francés de otra prueba con un transbordo a Sevilla. Es independiente del aviso de Málaga.'
    if file:
        screen='<img alt="'+stage+'" src="data:image/png;base64,'+b64encode(Path('capturas',file+'.png').read_bytes()).decode()+'">'
    rail=''.join(f'<a href="#{j+1}" aria-label="{s[1]}" class="{"done" if j<=i else ""}"></a>' for j,s in enumerate(steps))
    html+=f'''<section class="{'active' if not i else ''}"><article><header>Tren<b>Link</b>　<small>M1 · En Ruta · AVE 02076</small></header><nav>{rail}</nav><strong>0{i+1} / 06　{stage}</strong><h1>{title}</h1><p>{body}</p>
    {'<button class="back" onclick="go(-1)" aria-label="Anterior">←</button>' if i else ''}<button onclick="go(1)">{action}　→</button><footer><small>Reto 1 · Información al viajero en tiempo real<br>Equipo 1 · Demo Madrid–Granada · Tramas simuladas</small></footer></article><aside onclick="go(1)">{screen}</aside>{extra}</section>'''
html+='''<script>
let n=0;function show(){n=Math.min(5,Math.max(0,parseInt(location.hash.slice(1)) -1||0));document.querySelectorAll('section').forEach((el,i)=>el.classList.toggle('active',i===n));scrollTo(0,0)}
function go(d){location.hash=(n+d+6)%6+1}
onhashchange=show;onkeydown=e=>{if(e.key==='ArrowRight')go(1);if(e.key==='ArrowLeft')go(-1)};show()
</script></body></html>'''
path=Path('TrenLink-M1.html').resolve()
path.write_text(html)
with sync_playwright() as pw:
    with pw.chromium.launch(executable_path=os.getenv('CHROME'),args=['--no-sandbox']) as browser:
        page=browser.new_page(viewport={'width':1280,'height':900})
        page.goto(path.as_uri())
        page.pdf(path='TrenLink-M1.pdf',prefer_css_page_size=True,print_background=True)
        for i in range(6):
            page.locator('section.active button:last-of-type').click()
            page.wait_for_selector(f'section:nth-of-type({(i+1)%6+1}).active')
