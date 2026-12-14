/* Roda no <head> da apresentação, antes de pintar.
   1) O PWA instalado com o manifesto antigo (start_url ./index.html) abre em "/".
      Instalado é app: vai direto para /app, sem mostrar a apresentação.
   2) Marca a página para as animações de entrada (classe "anima"), menos para quem
      pediu menos movimento. Se o site.js não carregar em 4 s, tira a marca e a
      página fica estática e inteira (formulário à mostra). */
'use strict';
(function(){
  var instalado = (window.matchMedia && matchMedia('(display-mode: standalone)').matches) || navigator.standalone === true;
  if(instalado){ location.replace('/app' + location.hash); return; }
  var raiz = document.documentElement;
  if(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  raiz.classList.add('anima');
  setTimeout(function(){ if(!raiz.classList.contains('site-ok')) raiz.classList.remove('anima'); }, 4000);
})();
