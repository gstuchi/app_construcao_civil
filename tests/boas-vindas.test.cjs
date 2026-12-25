'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { montaEmail, primeiroNome } = require('../notificacoes/boas-vindas.js');

test('e-mail chama pelo primeiro nome e fala da lista', ()=>{
  const e = montaEmail({ nome: 'Maria da Silva', querTestar: false });
  assert.equal(e.assunto, 'Você está na lista do Custta');
  assert.match(e.texto, /^Oi, Maria!/);
  assert.match(e.texto, /lista de espera do Custta/);
  assert.match(e.texto, /https:\/\/custta\.com\.br\/app/);
  assert.doesNotMatch(e.texto, /convite/);
  assert.match(e.html, /<strong>Oi, Maria!<\/strong>/);
});

test('quem pediu para testar fica sabendo do convite', ()=>{
  const e = montaEmail({ nome: 'João', querTestar: true });
  assert.match(e.texto, /testar a versão de iPhone/);
  assert.match(e.html, /mandamos o convite/);
});

test('nome de quem se inscreveu não vira HTML nem quebra o assunto', ()=>{
  const e = montaEmail({ nome: '<img src=x onerror=alert(1)>', querTestar: false });
  assert.doesNotMatch(e.html, /<img/);
  assert.match(e.html, /&lt;img/);
  assert.equal(primeiroNome('Ana\r\nBcc: outro@exemplo.com'), 'Ana');
  assert.equal(primeiroNome('   '), '');
  assert.equal(Array.from(primeiroNome('x'.repeat(90))).length, 40);
  assert.match(montaEmail({ nome: '', querTestar: false }).texto, /^Oi!/);
});

test('o texto não usa travessão', ()=>{
  for(const querTestar of [true, false]){
    const e = montaEmail({ nome: 'Maria', querTestar });
    assert.doesNotMatch(e.texto + e.html + e.assunto, /—/);
  }
});

/* ---------- api/boas-vindas.js, com um Firestore de mentira em memória ---------- */
const { criarHandler, enviaResend, hashEmail } = require('../api/boas-vindas.js');

const AGORA = Date.parse('2026-12-14T18:00:00Z');
const ID = 'A'.repeat(20);
const ENV = { RESEND_API_KEY: 'chave', FIREBASE_SERVICE_ACCOUNT: '{}' };

function bancoFalso(docs = {}){
  const ref = (col, id) => {
    const k = col + '/' + id;
    return {
      k,
      get: async () => ({ exists: k in docs, data: () => docs[k] }),
      update: async v => { docs[k] = { ...docs[k], ...v }; },
      delete: async () => { delete docs[k]; },
    };
  };
  const db = {
    collection: col => ({ doc: id => ref(col, id) }),
    runTransaction: async fn => fn({
      get: r => r.get(),
      set: (r, v) => { docs[r.k] = { ...(docs[r.k] || {}), ...v }; },
      update: (r, v) => { docs[r.k] = { ...docs[r.k], ...v }; },
      create: (r, v) => { if(r.k in docs) throw new Error('existe'); docs[r.k] = v; },
    }),
  };
  return { db, docs };
}
const inscricao = (min = 1, extra = {}) => ({
  nome: 'Maria Souza', email: 'maria@exemplo.com', querTestar: true,
  criadoEm: { toMillis: () => AGORA - min * 60000 }, ...extra,
});
function resposta(){
  const r = { status: 0, corpo: null };
  r.res = { status(c){ r.status = c; return this; }, json(b){ r.corpo = b; return this; } };
  return r;
}
async function chama({ docs = {}, env = ENV, corpo = { id: ID }, metodo = 'POST', falha = false } = {}){
  const banco = bancoFalso(docs), enviados = [], r = resposta();
  const enviar = async e => { if(falha) throw new Error('fora do ar'); enviados.push(e); };
  const carregar = () => ({ db: banco.db, FieldValue: { serverTimestamp: () => 'hora' }, enviar });
  await criarHandler(carregar, env, () => AGORA)({ method: metodo, body: corpo }, r.res);
  return { ...r, enviados, docs: banco.docs };
}

test('sem chave da Resend ou conta de serviço fica desligada (503) e não toca o banco', async()=>{
  for(const env of [{}, { RESEND_API_KEY: 'x' }, { FIREBASE_SERVICE_ACCOUNT: '{}' }]){
    const r = await chama({ env, docs: { ['listaEspera/' + ID]: inscricao() } });
    assert.equal(r.status, 503); assert.equal(r.enviados.length, 0);
  }
});

test('só aceita POST com id no formato do site.js', async()=>{
  assert.equal((await chama({ metodo: 'GET' })).status, 405);
  assert.equal((await chama({ corpo: { id: 'curto' } })).status, 400);
  assert.equal((await chama({ corpo: { email: 'vitima@exemplo.com' } })).status, 400);
  assert.equal((await chama({ corpo: 'não é json' })).status, 400);
  assert.equal((await chama({ corpo: JSON.stringify({ id: 'B'.repeat(20) }) })).status, 404);
});

test('inscrição nova recebe o e-mail no endereço gravado, e só uma vez', async()=>{
  const docs = { ['listaEspera/' + ID]: inscricao() };
  const r = await chama({ docs });
  assert.equal(r.status, 200); assert.deepEqual(r.corpo, { situacao: 'enviado' });
  assert.equal(r.enviados.length, 1);
  assert.equal(r.enviados[0].para, 'maria@exemplo.com');
  assert.equal(r.enviados[0].chave, 'boas-vindas/' + ID);
  assert.match(r.enviados[0].texto, /^Oi, Maria!/);
  assert.equal(docs['listaEspera/' + ID].boasVindas, 'enviado');
  assert.equal(docs['boasVindasDia/2026-12-14'].enviados, 1);
  assert.ok(docs['boasVindas/' + hashEmail('maria@exemplo.com')]);
  const de_novo = await chama({ docs });
  assert.equal(de_novo.status, 200); assert.equal(de_novo.enviados.length, 0);
});

test('o mesmo endereço em outra inscrição não recebe de novo', async()=>{
  const outro = 'C'.repeat(20);
  const docs = {
    ['listaEspera/' + ID]: inscricao(),
    ['listaEspera/' + outro]: inscricao(1, { email: 'MARIA@exemplo.com' }),
  };
  await chama({ docs });
  const r = await chama({ docs, corpo: { id: outro } });
  assert.equal(r.status, 200); assert.deepEqual(r.corpo, { situacao: 'endereco-repetido' });
  assert.equal(r.enviados.length, 0);
});

test('inscrição antiga não dispara e-mail', async()=>{
  const r = await chama({ docs: { ['listaEspera/' + ID]: inscricao(16) } });
  assert.equal(r.status, 410); assert.equal(r.enviados.length, 0);
  const semHora = await chama({ docs: { ['listaEspera/' + ID]: inscricao(1, { criadoEm: null }) } });
  assert.equal(semHora.status, 410);
});

test('passou do teto do dia, não envia', async()=>{
  const docs = { ['listaEspera/' + ID]: inscricao(), 'boasVindasDia/2026-12-14': { enviados: 3 } };
  const r = await chama({ docs, env: { ...ENV, BOAS_VINDAS_TETO_DIA: '3' } });
  assert.equal(r.status, 429); assert.equal(r.enviados.length, 0);
  assert.equal(docs['listaEspera/' + ID].boasVindas, undefined);
});

test('falha no envio responde 502 e solta a marca do endereço', async()=>{
  const docs = { ['listaEspera/' + ID]: inscricao() };
  const r = await chama({ docs, falha: true });
  assert.equal(r.status, 502);
  assert.equal(docs['listaEspera/' + ID].boasVindas, 'falhou');
  assert.equal(docs['boasVindas/' + hashEmail('maria@exemplo.com')], undefined);
});

test('enviaResend manda remetente, resposta, chave de idempotência e o texto', async()=>{
  const pedidos = [];
  const buscar = async (url, op) => { pedidos.push({ url, op }); return { ok: true, status: 200 }; };
  await enviaResend({ RESEND_API_KEY: 're_x' }, buscar)({ para: 'a@b.co', assunto: 'S', texto: 'T', html: 'H', chave: 'k1' });
  const { url, op } = pedidos[0];
  assert.equal(url, 'https://api.resend.com/emails');
  assert.equal(op.headers.Authorization, 'Bearer re_x');
  assert.equal(op.headers['Idempotency-Key'], 'k1');
  assert.deepEqual(JSON.parse(op.body), {
    from: 'Custta <oi@custta.com.br>', reply_to: 'suportecustta@gmail.com',
    to: ['a@b.co'], subject: 'S', text: 'T', html: 'H',
  });
  const recusa = enviaResend({ RESEND_API_KEY: 're_x' }, async () => ({ ok: false, status: 422 }));
  await assert.rejects(recusa({ para: 'a@b.co', assunto: 'S', texto: 'T', html: 'H', chave: 'k' }), /resend 422/);
});
