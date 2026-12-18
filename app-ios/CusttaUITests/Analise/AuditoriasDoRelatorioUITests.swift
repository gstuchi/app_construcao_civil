import XCTest

/* As auditorias de acessibilidade do Relatório (etapa 4, marco 3), num job só delas, o auditoria-etapa4-c. O
   auditoria-etapa4-b mediu até 33,3 min depois do 2c (#173, run 49687150757) e, com as do Relatório, ~10 a ~15 min
   pelo plano do marco 3 (nota 2), chegaria ao portão de 45 min ou passaria dele no pior run. A classe nasce no PR só de
   CI que abre o marco, com a auditoria da evolução na letra padrão, que saiu do auditoria-etapa4-b sem mudar
   (AuditoriaDaEvolucao.swift): ela não toca na tela, porque a posição vem do gancho e da rolagem fixa, e o 1º teste de
   um job pega o simulador frio, em que os primeiros toques depois do boot se perdem (AuditoriaDoValeAPena.swift). O
   XCTest roda os testes da classe em ordem alfabética: as auditorias do Relatório entram com nome depois de
   `testEvolucaoNaLetraPadrao`, como `testRelatorio…`, para ela seguir abrindo o job. A máquina desta classe é a do
   AuditoriaUITests (`AuditoriaDeTela`). As auditorias chegam aqui como `extension` desta classe, nos arquivos delas da
   pasta. */
final class AuditoriasDoRelatorioUITests: XCTestCase, AuditoriaDeTela {}
