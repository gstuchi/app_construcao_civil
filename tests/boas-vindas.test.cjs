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
