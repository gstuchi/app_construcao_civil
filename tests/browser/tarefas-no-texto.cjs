/* Guarda do nome da lista: na tela, "Tarefas" (decisão de 30/11/2026). Varre o que se lê e o que o leitor de tela fala,
   atrás de "afazer": o texto da página, mesmo escondido (o textContent pega o display:none), e os aria-label, title,
   placeholder e alt. Passa pela obra com tarefas e pela sem nenhuma, por Ajustes depois do toque no botão das notificações
   (que escreve a NOTIF_NOTA_PADRAO do app.js na nota), pelo convite das notificações, escondido, e pela política de
   privacidade. O código e o blob seguem dizendo `afazeres` (ids, chave do blob): a guarda só olha o que chega à pessoa.
   Precisa de `node tests/browser/servidor.cjs` no ar (porta 8123). */
const assert=require('node:assert/strict');
const {chromium}=require('playwright');

const OBRAS=[{id:'o',nome:'Casa Alphaville',dataInicio:'2026-01-10',gastos:[],
    afazeres:[{id:'a1',texto:'Comprar tinta',feito:false},{id:'a2',texto:'Pagar pedreiro',feito:true}]},
  {id:'v',nome:'Sobrado Centro',dataInicio:'2026-01-10',gastos:[],afazeres:[]}];

// Roda na página: cada texto com "afazer", dos nós de texto do body e dos atributos que se leem ou se ouvem.
const varrer=()=>{
  const achados=[],re=/afazer/i;
  const w=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT);
  for(let n=w.nextNode();n;n=w.nextNode()) if(re.test(n.nodeValue)) achados.push(`${location.pathname} texto: ${n.nodeValue.trim().slice(0,90)}`);
  for(const el of document.querySelectorAll('[aria-label],[title],[placeholder],[alt]'))
    for(const a of ['aria-label','title','placeholder','alt']){
      const v=el.getAttribute(a); if(v&&re.test(v)) achados.push(`${location.pathname} ${a}: ${v}`);
    }
  if(re.test(document.title)) achados.push(`${location.pathname} título: ${document.title}`);
  return achados;
};

(async()=>{
  const browser=await chromium.launch();
  try{
    const ctx=await browser.newContext({serviceWorkers:'block',viewport:{width:393,height:852}});
    await ctx.route('**/cloud.js',r=>r.fulfill({contentType:'text/javascript',body:''}));
    await ctx.route('https://**/*',r=>r.abort());
    await ctx.addInitScript(()=>{
      sessionStorage.setItem('splashVista','1');
      window.CLOUD={user:()=>({uid:'teste'}),onAuth:cb=>cb({uid:'teste'}),watchDados:()=>()=>{},
        saveDados:()=>Promise.resolve(),estado:()=>'ocioso'};
    });
    const page=await ctx.newPage();
    const achados=[];
    const juntar=async()=>achados.push(...await page.evaluate(varrer));
    await page.goto('http://localhost:8123/app');
    await page.evaluate(obras=>{document.getElementById('auth')?.classList.add('hidden');document.body.classList.remove('locked');
      db=normaliza({obras,config:{taxaMensal:1,topicosCustom:[]}});dadosCarregados=true;renderAll();},OBRAS);
    // A obra com uma pendente e uma feita ("Marcar feita", "Desmarcar tarefa", "Apagar tarefa") e a sem nenhuma (o vazio).
    // A nota de Ajustes ainda tem o texto do index.html, e o convite está no DOM, escondido.
    for(const id of ['o','v']){ await page.evaluate(i=>openObra(i),id); await juntar(); }
    // Ajustes: o push fica preso antes da rede, e o toque no botão troca a nota pela NOTIF_NOTA_PADRAO.
    await page.evaluate(()=>{ OBRA_PUSH.suportado=()=>true; OBRA_PUSH.permissao=async()=>'default';
      OBRA_PUSH.inscrito=()=>new Promise(()=>{}); showView('ajustes'); });
    await page.locator('#ajNotif').click();
    assert.equal(await page.locator('#ajNotifNota').textContent(),await page.evaluate(()=>NOTIF_NOTA_PADRAO),
      'o toque escreve a NOTIF_NOTA_PADRAO na nota');
    await juntar();
    await page.goto('http://localhost:8123/privacidade.html');
    assert.match(await page.locator('body').textContent(),/Versão vigente/,'a política carregou');
    await juntar();
    assert.deepEqual(achados,[],`"afazer" no que se lê ou se ouve:\n${achados.join('\n')}`);
    console.log('ok - nada de "afazer" no que se lê ou se ouve: obra com tarefas e sem, nota e convite das notificações, privacidade');
  }finally{ await browser.close(); }
})().catch(e=>{ console.error(e); process.exit(1); });
