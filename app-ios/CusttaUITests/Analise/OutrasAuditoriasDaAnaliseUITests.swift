import XCTest

/* As auditorias de acessibilidade da análise (etapa 4, marco 2) que rodam à parte do auditoria-etapa4, num job só
   delas, o auditoria-etapa4-b: as do "Vale a pena?" (AuditoriaDoValeAPena.swift) e a da evolução do 2c na maior letra
   (AuditoriaDaEvolucao.swift). A da letra padrão foi ao auditoria-etapa4-c, que ela abre (AuditoriasDoRelatorioUITests),
   no PR só de CI do marco 3. No 7º push do 2b (#165), as do "Vale a pena?" levaram 9,0 dos 35,1 min do
   auditoria-etapa4. A cena da legenda do gasto por mês ficou no auditoria-etapa4, com as outras do gasto por mês
   (Lupa, 13/12). A evolução veio pela regra dos 35 min (Lupa, 14/12, 00h48): se a base do 2c, com os commits 1 a 4
   e a legenda, passasse de 35 min, ela vinha para cá. O rerun do 1º push do 2c (#170, run 49227158865, tentativa 2)
   mediu o auditoria-etapa4 em 43,9 min (teste de 42,9), com a legenda e sem as auditorias da evolução, contra
   34,7 min no #168 (run 49175169126). A evolução soma ~7,2 min na CI, pela razão CI/Mac do gasto por mês no #168
   (1,88 na letra padrão, 3,09 na maior): lá, ela levaria o job a ~51 dos 60 min do limite. Ela fica aqui (decisão
   do Giovani, 14/12), e este job mediu 33,2 min (teste de 32,4) com ela, na run 49320070163; sem ela, o job tinha
   levado 22,9 min no #168 (run 49175169126) e 21,8 min no 1º push do #170 (run 49227158865). O yml não mudou, e o
   nome não prende o job a nenhuma tela. As auditorias da evolução não tocam na tela: a posição vem do gancho e da
   rolagem fixa, por argumento; o testContrasteDoValeAPenaNosDoisTemas segue abrindo o job. A máquina desta classe é
   a do AuditoriaUITests (`AuditoriaDeTela`): o que fica de fora e por quê está lá. As auditorias chegam aqui como
   `extension` desta classe, nos arquivos delas da pasta. */
final class OutrasAuditoriasDaAnaliseUITests: XCTestCase, AuditoriaDeTela {}
