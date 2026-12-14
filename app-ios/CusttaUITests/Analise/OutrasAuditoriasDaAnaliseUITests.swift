import XCTest

/* As auditorias de acessibilidade da análise (etapa 4, marco 2) que rodam à parte do auditoria-etapa4, num job só
   delas, o auditoria-etapa4-b: as do "Vale a pena?" (AuditoriaDoValeAPena.swift) e as da evolução do 2c
   (AuditoriaDaEvolucao.swift). No 7º push do 2b (#165), as do "Vale a pena?" levaram 9,0 dos 35,1 min do
   auditoria-etapa4. A cena da legenda do gasto por mês ficou no auditoria-etapa4, com as outras do gasto por mês
   (Lupa, 13/12). A evolução veio pela regra dos 35 min (Lupa, 14/12, 00h48): se a base do 2c, com os commits 1 a 4
   e a legenda, passasse de 35 min, ela vinha para cá. A medida não saiu: no 1º push do 2c (#170, run 49227158865),
   o auditoria-etapa4 ficou sem máquina. A dupla (Forja e Lupa) decidiu às 05h31 de 14/12 pela projeção, com a
   legenda nos números. O auditoria-etapa4 mediu 34,7 min no #168 (run 49175169126), sem as cenas da legenda do
   gasto por mês (1,2 a 2,3 min na CI): a base fica em ~35,9 a 37,0 min. A evolução soma ~7,2 min na CI, pela razão
   CI/Mac do gasto por mês no #168 (1,88 na letra padrão, 3,09 na maior). Se ficasse lá, o auditoria-etapa4 iria a
   ~43 a 44 min; com ela aqui, ele fica em 36 a 37, e este job vai a 29 a 30 (mediu 22,9 e 21,8). O Orquestrador
   pode desfazer com a medida do rerun. O yml não mudou, e o nome não prende o job a nenhuma tela. As auditorias da
   evolução não tocam na tela: a posição vem do gancho e da rolagem fixa, por argumento; o
   testContrasteDoValeAPenaNosDoisTemas segue abrindo o job. A máquina desta classe é a do AuditoriaUITests
   (`AuditoriaDeTela`): o que fica de fora e por quê está lá. As auditorias chegam aqui como `extension` desta
   classe, nos arquivos delas da pasta. */
final class OutrasAuditoriasDaAnaliseUITests: XCTestCase, AuditoriaDeTela {}
