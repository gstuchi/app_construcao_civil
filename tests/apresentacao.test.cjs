'use strict';
/* Página de apresentação (index.html) e a mudança do app para /app.
   Trava o que, se quebrar, some com o app de quem já usa: o PWA instalado com o
   manifesto antigo abre em "/" e precisa ir para /app, e o offline de "/" cai no app. */
const { test } = require('node:test');
const assert = require('node:assert');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const raiz = path.join(__dirname, '..');
const ler = f => readFileSync(path.join(raiz, f), 'utf8');
const site = require('../site.js');

function rodaInicio({ instalado, standalone, menosMovimento, hash = '' }){
  const destinos = [], classes = new Set();
  const ctx = {
    window: { matchMedia: q => ({ matches: q.includes('standalone') ? !!instalado : !!menosMovimento }) },
    navigator: { standalone: !!standalone },
    location: { hash, replace: u => destinos.push(u) },
    document: { documentElement: { classList: { add: c => classes.add(c), remove: c => classes.delete(c), contains: c => classes.has(c) } } },
    setTimeout: () => {},
  };
  ctx.matchMedia = ctx.window.matchMedia;
  vm.runInNewContext(ler('inicio-pwa.js'), ctx);
  return { destinos, classes };
}

test('PWA instalado que abre na raiz vai direto para /app, com o hash', () => {
  assert.deepStrictEqual(rodaInicio({ instalado: true, hash: '#obra=abc' }).destinos, ['/app#obra=abc']);
  assert.deepStrictEqual(rodaInicio({ standalone: true }).destinos, ['/app']);
});

test('no navegador a apresentação fica, e só anima para quem não pediu menos movimento', () => {
  const normal = rodaInicio({});
  assert.deepStrictEqual(normal.destinos, []);
  assert.ok(normal.classes.has('anima'));
  assert.ok(!rodaInicio({ menosMovimento: true }).classes.has('anima'));
});

test('a apresentação carrega o desvio do PWA no <head>, antes de qualquer outra coisa', () => {
  const html = ler('index.html');
  const cabeca = html.slice(0, html.indexOf('</head>'));
  assert.ok(cabeca.includes('<script src="inicio-pwa.js"></script>'));
  assert.ok(cabeca.indexOf('inicio-pwa.js') < cabeca.indexOf('site.css'));
  assert.ok(/href="\/app"/.test(html), 'a apresentação precisa de um caminho para entrar no app');
  assert.ok(html.includes('<link rel="manifest" href="manifest.json">'));
});

test('manifesto, service worker e vercel.json apontam o app para /app', () => {
  const manifesto = JSON.parse(ler('manifest.json'));
  assert.strictEqual(manifesto.start_url, './app');
  assert.strictEqual(manifesto.scope, './');
  const sw = ler('sw.js');
  assert.ok(sw.includes("'./app'"), 'o app em /app precisa estar no precache');
  assert.ok(!/'\.\/index\.html'/.test(sw), 'a apresentação não entra no precache do app');
  assert.ok(sw.includes("(caminho === '/' || caminho === '/index.html')) return caches.match('./app')"),
    'offline, abrir a raiz cai no app (PWA antigo)');
  const vercel = JSON.parse(ler('vercel.json'));
  assert.deepStrictEqual(vercel.rewrites.find(r => r.source === '/app'), { source: '/app', destination: '/app.html' });
});

test('inscrição vai no formato que as rules aceitam', () => {
  const id = site.novoId();
  assert.match(id, /^[A-Za-z0-9]{20}$/);
  const corpo = site.corpoDaInscricao(id, { nome: 'Maria', email: 'maria@exemplo.com', querTestar: false });
  const w = corpo.writes[0];
  assert.ok(w.update.name.endsWith('/documents/listaEspera/' + id));
  assert.deepStrictEqual(Object.keys(w.update.fields).sort(), ['email', 'nome', 'querTestar']);
  assert.deepStrictEqual(w.currentDocument, { exists: false });
  assert.deepStrictEqual(w.updateTransforms, [{ fieldPath: 'criadoEm', setToServerValue: 'REQUEST_TIME' }]);
  const rules = ler('firestore.rules');
  assert.ok(rules.includes("hasOnly(['nome', 'email', 'querTestar', 'criadoEm'])"), 'rules e site.js precisam gravar os mesmos campos');
});

test('depois de gravar, o site pede o e-mail de boas-vindas mandando só o id', async () => {
  const pedidos = [];
  await site.pedeBoasVindas('A'.repeat(20), async (url, op) => { pedidos.push({ url, op }); return { ok: true }; });
  assert.strictEqual(pedidos[0].url, '/api/boas-vindas');
  assert.strictEqual(pedidos[0].op.method, 'POST');
  assert.deepStrictEqual(JSON.parse(pedidos[0].op.body), { id: 'A'.repeat(20) });
  await site.pedeBoasVindas('A'.repeat(20), async () => { throw new Error('sem rede'); });
  await site.pedeBoasVindas('A'.repeat(20), () => { throw new Error('quebrou na hora'); });
  const js = ler('site.js');
  assert.ok(js.indexOf('pedeBoasVindas(id)') > js.indexOf("if(!r.ok) throw new Error('http '"),
    'o e-mail só é pedido depois que a inscrição foi gravada');
});

test('validação do formulário espelha os limites das rules', () => {
  assert.strictEqual(site.valida({ nome: 'Maria', email: 'maria@exemplo.com' }), '');
  assert.notStrictEqual(site.valida({ nome: 'M', email: 'maria@exemplo.com' }), '');
  assert.notStrictEqual(site.valida({ nome: 'x'.repeat(81), email: 'maria@exemplo.com' }), '');
  assert.notStrictEqual(site.valida({ nome: 'Maria', email: 'maria' }), '');
  assert.notStrictEqual(site.valida({ nome: 'Maria', email: 'a@b.co' + 'x'.repeat(260) }), '');
});

test('o formulário pede só nome, e-mail e se quer testar', () => {
  const html = ler('index.html');
  const form = html.slice(html.indexOf('<form id="formLista"'), html.indexOf('</form>'));
  const nomes = [...form.matchAll(/<input[^>]*\bname="([^"]+)"/g)].map(m => m[1]).sort();
  assert.deepStrictEqual(nomes, ['email', 'nome', 'querTestar', 'site'], 'site é a isca anti-robô, não é gravado');
  assert.ok(form.includes('privacidade.html'));
});
