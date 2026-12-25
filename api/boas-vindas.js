'use strict';
/* E-mail de boas-vindas da lista de espera. O site.js chama depois de gravar a inscrição e manda
   só o id do documento; o endereço sai do Firestore, nunca do pedido. Inerte (503) até existirem
   RESEND_API_KEY e FIREBASE_SERVICE_ACCOUNT na Vercel, e a inscrição não depende desta função.
   Contra quem quiser usar o Custta para mandar e-mail a terceiros: só inscrição de até 15 minutos,
   um e-mail por inscrição, um por endereço (marca em boasVindas/{sha256 do e-mail}) e um teto
   por dia (boasVindasDia/{AAAA-MM-DD}), abaixo dos 100 por dia do plano grátis da Resend.
   As três coleções só são tocadas pelo Admin SDK; as rules negam o resto ao cliente. */
const { createHash } = require('node:crypto');
const { montaEmail } = require('../notificacoes/boas-vindas.js');

const ID = /^[A-Za-z0-9]{20}$/;
const JANELA_MS = 15 * 60 * 1000;
const TETO_PADRAO = 80;
const REMETENTE_PADRAO = 'Custta <oi@custta.com.br>';
const RESPOSTA_PADRAO = 'suportecustta@gmail.com';

const hashEmail = email => createHash('sha256').update(String(email).toLowerCase()).digest('hex');
const diaUtc = ms => new Date(ms).toISOString().slice(0, 10);

/* Envio pela API HTTP da Resend, com fetch nativo (nenhuma dependência nova).
   A chave de idempotência evita e-mail duplicado se a Vercel repetir o pedido. */
function enviaResend(env, buscar = fetch){
  return async function enviar({ para, assunto, texto, html, chave }){
    const r = await buscar('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer ' + env.RESEND_API_KEY,
        'Content-Type': 'application/json',
        'Idempotency-Key': chave,
      },
      body: JSON.stringify({
        from: env.EMAIL_REMETENTE || REMETENTE_PADRAO,
        reply_to: env.EMAIL_RESPOSTA || RESPOSTA_PADRAO,
        to: [para], subject: assunto, text: texto, html,
      }),
    });
    if(!r.ok) throw new Error('resend ' + r.status);
  };
}

function carregarPadrao(env){
  const { depsAdmin } = require('../notificacoes/admin.js');
  const { db, FieldValue } = depsAdmin(env.FIREBASE_SERVICE_ACCOUNT);
  return { db, FieldValue, enviar: enviaResend(env) };
}

/* Numa transação: confere a inscrição, a marca do endereço e o teto do dia, e reserva o envio. */
async function reservar(db, id, agora, teto){
  const inscRef = db.collection('listaEspera').doc(id);
  return db.runTransaction(async tx => {
    const insc = await tx.get(inscRef);
    if(!insc.exists) return { codigo: 404, erro: 'inscricao nao encontrada' };
    const d = insc.data();
    if(d.boasVindas) return { codigo: 200, situacao: 'ja-tratada' };
    const criado = d.criadoEm && typeof d.criadoEm.toMillis === 'function' ? d.criadoEm.toMillis() : 0;
    if(!criado || agora - criado > JANELA_MS || criado - agora > 60 * 1000) return { codigo: 410, erro: 'fora da janela' };
    const marcaRef = db.collection('boasVindas').doc(hashEmail(d.email));
    const diaRef = db.collection('boasVindasDia').doc(diaUtc(agora));
    const marca = await tx.get(marcaRef);
    const dia = await tx.get(diaRef);
    if(marca.exists){
      tx.update(inscRef, { boasVindas: 'endereco-repetido' });
      return { codigo: 200, situacao: 'endereco-repetido' };
    }
    const enviados = dia.exists ? Number(dia.data().enviados) || 0 : 0;
    if(enviados >= teto) return { codigo: 429, erro: 'teto do dia' };
    tx.set(diaRef, { enviados: enviados + 1 }, { merge: true });
    tx.create(marcaRef, { id, em: agora });
    tx.update(inscRef, { boasVindas: 'enviando' });
    return { codigo: 'reservado', d, marcaRef, inscRef };
  });
}

function criarHandler(carregar = carregarPadrao, env = process.env, relogio = Date.now){
  return async function handler(req, res){
    if(!env.RESEND_API_KEY || !env.FIREBASE_SERVICE_ACCOUNT) return res.status(503).json({ erro: 'e-mail desativado' });
    if(req.method !== 'POST') return res.status(405).json({ erro: 'use POST' });
    let corpo = req.body;
    if(typeof corpo === 'string'){ try{ corpo = JSON.parse(corpo); }catch{ corpo = null; } }
    const id = corpo && corpo.id;
    if(typeof id !== 'string' || !ID.test(id)) return res.status(400).json({ erro: 'id invalido' });
    const teto = Number(env.BOAS_VINDAS_TETO_DIA) > 0 ? Number(env.BOAS_VINDAS_TETO_DIA) : TETO_PADRAO;
    let deps, r;
    try{
      deps = carregar(env);
      r = await reservar(deps.db, id, relogio(), teto);
    }catch(err){
      console.error(err);
      return res.status(500).json({ erro: 'falha ao reservar' });
    }
    if(r.codigo !== 'reservado') return res.status(r.codigo).json(r.erro ? { erro: r.erro } : { situacao: r.situacao });
    try{
      await deps.enviar({ para: r.d.email, chave: 'boas-vindas/' + id, ...montaEmail(r.d) });
      await r.inscRef.update({ boasVindas: 'enviado', boasVindasEm: deps.FieldValue.serverTimestamp() });
      return res.status(200).json({ situacao: 'enviado' });
    }catch(err){
      console.error(err);
      /* Solta a marca do endereço: uma inscrição nova com o mesmo e-mail pode tentar de novo. */
      await Promise.allSettled([r.marcaRef.delete(), r.inscRef.update({ boasVindas: 'falhou' })]);
      return res.status(502).json({ erro: 'falha no envio' });
    }
  };
}

module.exports = criarHandler();
module.exports.criarHandler = criarHandler;
module.exports.enviaResend = enviaResend;
module.exports.hashEmail = hashEmail;
