'use strict';
/* Texto do e-mail de boas-vindas da lista de espera (api/boas-vindas.js envia).
   Puro, sem rede: monta assunto, texto e HTML a partir do que a pessoa escreveu no
   formulário. O nome vem de quem se inscreveu, então só entra no HTML escapado. */

const SITE = 'https://custta.com.br';
const APP = 'https://custta.com.br/app';

/* Primeiro nome, sem quebra de linha nem caractere de controle, com no máximo 40 letras. */
function primeiroNome(nome){
  const limpo = String(nome || '').replace(/[\u0000-\u001f\u007f]/g, ' ').trim().split(/\s+/)[0] || '';
  return Array.from(limpo).slice(0, 40).join('');
}

function escapaHtml(s){
  return String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
}

function montaEmail({ nome, querTestar }){
  const primeiro = primeiroNome(nome);
  const ola = primeiro ? `Oi, ${primeiro}!` : 'Oi!';
  const assunto = 'Você está na lista do Custta';
  const paragrafos = [
    'Obrigado por entrar na lista de espera do Custta. Você vai ser um dos primeiros a saber quando o app chegar à App Store.',
    querTestar
      ? 'Você pediu para testar a versão de iPhone antes do lançamento. Quando o teste abrir, mandamos o convite para este e-mail.'
      : 'Quando o Custta chegar à App Store, avisamos por aqui.',
    `Enquanto isso, o Custta já funciona no navegador do celular ou do computador, em ${APP}.`,
  ];
  const texto = [ola, '', ...paragrafos.flatMap(p => [p, '']), 'Até logo,', 'Giovani, do Custta', SITE, ''].join('\n');
  const p = t => `<p style="margin:0 0 16px">${t}</p>`;
  const html = '<!doctype html><html lang="pt-BR"><body style="margin:0;padding:24px;background:#04100C;color:#EAFFF6;' +
    'font-family:-apple-system,Segoe UI,Roboto,Helvetica,Arial,sans-serif;font-size:16px;line-height:1.5">' +
    '<div style="max-width:520px;margin:0 auto">' +
    p(`<strong>${escapaHtml(ola)}</strong>`) +
    p(escapaHtml(paragrafos[0])) +
    p(escapaHtml(paragrafos[1])) +
    p(`Enquanto isso, o Custta já funciona no navegador do celular ou do computador, em <a href="${APP}" style="color:#3AD17E">custta.com.br/app</a>.`) +
    p('Até logo,<br>Giovani, do Custta') +
    `<p style="margin:0;font-size:13px;color:#9FC4B4"><a href="${SITE}" style="color:#9FC4B4">custta.com.br</a></p>` +
    '</div></body></html>';
  return { assunto, texto, html };
}

module.exports = { montaEmail, primeiroNome, escapaHtml };
