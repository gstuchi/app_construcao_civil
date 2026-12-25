/* Apresentação (index.html): formulário da lista de espera.
   Sem SDK: grava direto na API REST do Firestore com a apiKey pública (a mesma do
   cloud.js). As rules só deixam criar listaEspera/{id} com nome, e-mail, querTestar
   e criadoEm igual à hora do servidor; ninguém lê nem altera pelo site.
   Depois de gravar, pede o e-mail de boas-vindas à função api/boas-vindas.js mandando
   só o id; se ela falhar ou estiver desligada, a inscrição continua valendo. */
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

  /* Não espera nem mostra nada: o e-mail é um extra, a inscrição já está gravada. */
  function pedeBoasVindas(id, buscar){
    try{
      return Promise.resolve((buscar || fetch)('/api/boas-vindas', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ id: id }),
        keepalive: true,
      })).catch(function(){});
    }catch(e){ return Promise.resolve(); }
  }

  function valida(d){
    if(d.nome.length < 2) return 'Escreva seu nome.';
    if(d.nome.length > 80) return 'Nome muito longo.';
    if(!EMAIL.test(d.email) || d.email.length > 254) return 'Confira o e-mail.';
    return '';
  }

  if(typeof module !== 'undefined') module.exports = { corpoDaInscricao: corpoDaInscricao, valida: valida, novoId: novoId, pedeBoasVindas: pedeBoasVindas };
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

  var nav = document.getElementById('nav');
  var progresso = nav && nav.querySelector('.progresso');
  var aparelho = document.getElementById('aparelho');
  var flutuas = document.querySelectorAll('.flutua');
  var globo = document.getElementById('globe');
  var declaracao = document.getElementById('declaracao');
  var palavras = [];

  /* a declaração ganha tinta palavra por palavra conforme rola */
  if(declaracao){
    var texto = declaracao.textContent.trim().split(/\s+/);
    declaracao.textContent = '';
    texto.forEach(function(p, i){
      var s = document.createElement('span');
      s.className = 'palavra';
      s.textContent = p;
      declaracao.appendChild(s);
      if(i < texto.length - 1) declaracao.appendChild(document.createTextNode(' '));
      palavras.push(s);
    });
    declaracao.classList.add('tinta');
  }

  var pedido = false;
  function aoRolar(){ if(!pedido){ pedido = true; requestAnimationFrame(quadro); } }
  function limita(v){ return v < 0 ? 0 : v > 1 ? 1 : v; }
  function quadro(){
    pedido = false;
    var y = window.scrollY, h = window.innerHeight;
    var total = document.documentElement.scrollHeight - h;
    if(nav) nav.classList.toggle('rolou', y > 12);
    if(progresso) progresso.style.transform = 'scaleX(' + (total > 0 ? limita(y / total) : 0).toFixed(4) + ')';
    if(aparelho){
      var r = aparelho.getBoundingClientRect();
      /* deitado enquanto o topo está embaixo da tela, de pé quando chega a 40% */
      aparelho.style.setProperty('--deita', limita((r.top - h * .35) / (h * .55)).toFixed(3));
    }
    Array.prototype.forEach.call(flutuas, function(f, i){
      f.style.transform = 'translate3d(0,' + (-y * (i ? .16 : .1)).toFixed(1) + 'px,0)';
    });
    if(globo) globo.style.opacity = (.5 * (1 - limita(y / (h * 1.1)))).toFixed(3);
    if(palavras.length){
      var d = declaracao.getBoundingClientRect();
      var feito = limita((h * .85 - d.top) / (d.height + h * .35));
      var ate = Math.round(feito * palavras.length);
      for(var i = 0; i < palavras.length; i++) palavras[i].classList.toggle('on', i < ate);
    }
  }
  window.addEventListener('scroll', aoRolar, { passive: true });
  window.addEventListener('resize', aoRolar);
  quadro();

  /* ---------- números que contam ---------- */
  var moeda = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL', maximumFractionDigits: 0 });
  var inteiro = new Intl.NumberFormat('pt-BR');
  function conta(el){
    var alvo = Number(el.getAttribute('data-conta'));
    var emMoeda = el.hasAttribute('data-moeda');
    var sufixo = el.getAttribute('data-sufixo') || '';
    var t0 = performance.now(), dur = emMoeda ? 1600 : 1200;
    function passo(t){
      var p = limita((t - t0) / dur), e = 1 - Math.pow(1 - p, 3);
      var v = Math.round(alvo * e);
      el.textContent = (emMoeda ? moeda.format(v) : inteiro.format(v)) + sufixo;
      if(p < 1) requestAnimationFrame(passo);
    }
    requestAnimationFrame(passo);
  }

  /* ---------- palco dos recursos (computador) ---------- */
  var palco = document.getElementById('palco');
  var camadas = document.getElementById('palcoCamadas');
  var palcoN = document.getElementById('palcoN');
  var recursos = document.querySelectorAll('.recurso');
  var cenas = [];
  Array.prototype.forEach.call(recursos, function(r){
    var c = r.querySelector('.cena');
    if(camadas && c){ var copia = c.cloneNode(true); camadas.appendChild(copia); cenas.push(copia); }
  });
  function mostraCena(n){
    if(palco) palco.setAttribute('data-cena', String(n));
    if(palcoN) palcoN.textContent = '0' + (n + 1);
    cenas.forEach(function(c, i){ c.classList.toggle('on', i === n); });
    Array.prototype.forEach.call(recursos, function(r, i){ r.classList.toggle('on', i === n); });
  }
  mostraCena(0);

  if(!('IntersectionObserver' in window)){
    Array.prototype.forEach.call(document.querySelectorAll('.numeros,.gigante'), function(el){ el.classList.add('visivel'); });
    return;
  }
  var vista = new IntersectionObserver(function(itens){
    itens.forEach(function(it){
      if(!it.isIntersecting) return;
      var el = it.target;
      el.classList.add('visivel');
      if(el.hasAttribute('data-conta')) conta(el);
      Array.prototype.forEach.call(el.querySelectorAll('[data-conta]'), conta);
      vista.unobserve(el);
    });
  }, { threshold: .35 });
  Array.prototype.forEach.call(document.querySelectorAll('.numeros,.gigante,.saldo-v[data-conta]'), function(el){ vista.observe(el); });

  var cenaObs = new IntersectionObserver(function(itens){
    itens.forEach(function(it){
      if(it.isIntersecting) mostraCena(Number(it.target.getAttribute('data-cena')) || 0);
    });
  }, { rootMargin: '-45% 0px -45% 0px' });
  Array.prototype.forEach.call(recursos, function(r){ cenaObs.observe(r); });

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
      var id = novoId();
      fetch(URL_COMMIT, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(corpoDaInscricao(id, d)),
      }).then(function(r){
        if(!r.ok) throw new Error('http ' + r.status);
        pedeBoasVindas(id);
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
