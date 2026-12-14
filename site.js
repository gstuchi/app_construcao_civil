/* Apresentação (index.html): formulário da lista de espera.
   Sem SDK: grava direto na API REST do Firestore com a apiKey pública (a mesma do
   cloud.js). As rules só deixam criar listaEspera/{id} com nome, e-mail, querTestar
   e criadoEm igual à hora do servidor; ninguém lê nem altera pelo site. */
'use strict';
(function(){
  var PROJETO = 'app-construcao-civil';
  var CHAVE = 'AIzaSyBqhDDa8IpXuXNq2kI2-NzzpjAGPCLNTKU';
  var BASE = 'projects/' + PROJETO + '/databases/(default)/documents';
  var URL_COMMIT = 'https://firestore.googleapis.com/v1/' + BASE + ':commit?key=' + CHAVE;
  var EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

  /* 20 letras e números, como os ids automáticos do Firestore. */
  function novoId(){
    var abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    var b = new Uint8Array(20), s = '';
    crypto.getRandomValues(b);
    for(var i = 0; i < b.length; i++) s += abc[b[i] % abc.length];
    return s;
  }

  function corpoDaInscricao(id, d){
    return {
      writes: [{
        update: {
          name: BASE + '/listaEspera/' + id,
          fields: {
            nome: { stringValue: d.nome },
            email: { stringValue: d.email },
            querTestar: { booleanValue: d.querTestar },
          },
        },
        currentDocument: { exists: false },
        updateTransforms: [{ fieldPath: 'criadoEm', setToServerValue: 'REQUEST_TIME' }],
      }],
    };
  }

  function valida(d){
    if(d.nome.length < 2) return 'Escreva seu nome.';
    if(d.nome.length > 80) return 'Nome muito longo.';
    if(!EMAIL.test(d.email) || d.email.length > 254) return 'Confira o e-mail.';
    return '';
  }

  if(typeof module !== 'undefined') module.exports = { corpoDaInscricao: corpoDaInscricao, valida: valida, novoId: novoId };
  if(typeof document === 'undefined') return;
  var raiz = document.documentElement;
  raiz.classList.add('site-ok');
  var anima = raiz.classList.contains('anima');

  /* ---------- lista de espera: o botão vira formulário ---------- */
  var cartao = document.getElementById('listaCartao');
  var abrir = document.getElementById('listaAbrir');
  function abreLista(foca){
    if(!cartao) return;
    cartao.classList.add('aberto');
    if(abrir) abrir.setAttribute('aria-expanded', 'true');
    if(foca){
      var nome = document.getElementById('listaNome');
      if(nome) setTimeout(function(){ nome.focus({ preventScroll: true }); }, anima ? 450 : 0);
    }
  }
  if(abrir) abrir.addEventListener('click', function(){ abreLista(true); });
  Array.prototype.forEach.call(document.querySelectorAll('[data-abre-lista]'), function(a){
    a.addEventListener('click', function(){ abreLista(true); });
  });
  if(location.hash === '#lista') abreLista(false);
  /* a luz do cartão segue o dedo ou o mouse */
  if(cartao && anima){
    var luz = cartao.querySelector('.luz');
    cartao.addEventListener('pointermove', function(e){
      var r = cartao.getBoundingClientRect();
      if(luz){
        luz.style.setProperty('--lx', ((e.clientX - r.left) / r.width * 100).toFixed(1) + '%');
        luz.style.setProperty('--ly', ((e.clientY - r.top) / r.height * 100).toFixed(1) + '%');
      }
    });
  }

  ligaFormulario();
  if(!anima) return;

  /* ---------- daqui para baixo, só movimento ---------- */
  requestAnimationFrame(function(){ requestAnimationFrame(function(){ raiz.classList.add('pronto'); }); });
  function ligaFormulario(){
    var form = document.getElementById('formLista');
    if(!form) return;
    var aviso = document.getElementById('listaAviso');
    var botao = document.getElementById('listaEnviar');

    function mostra(msg, tipo){
      aviso.textContent = msg;
      aviso.className = 'aviso' + (tipo ? ' ' + tipo : '');
    }

    form.addEventListener('submit', function(e){
      e.preventDefault();
      var d = {
        nome: document.getElementById('listaNome').value.trim().replace(/\s+/g, ' '),
        email: document.getElementById('listaEmail').value.trim().toLowerCase(),
        querTestar: document.getElementById('listaTestar').checked,
      };
      if(document.getElementById('listaSite').value){ mostra('Pronto, você está na lista.', 'ok'); form.reset(); return; }
      var erro = valida(d);
      if(erro){ mostra(erro, 'erro'); return; }
      botao.disabled = true;
      mostra('Enviando…');
      fetch(URL_COMMIT, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(corpoDaInscricao(novoId(), d)),
      }).then(function(r){
        if(!r.ok) throw new Error('http ' + r.status);
        form.reset();
        mostra(d.querTestar
          ? 'Pronto, ' + d.nome.split(' ')[0] + '! Você está na lista e vamos te chamar para testar.'
          : 'Pronto, ' + d.nome.split(' ')[0] + '! Você está na lista.', 'ok');
      }).catch(function(){
        mostra('Não deu para enviar agora. Confira a internet e tente de novo.', 'erro');
      }).then(function(){ botao.disabled = false; });
    });

  }
})();
