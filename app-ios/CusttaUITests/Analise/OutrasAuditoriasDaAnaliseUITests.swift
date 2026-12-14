import XCTest

/* As auditorias de acessibilidade da análise (etapa 4, marco 2) que rodam à parte do auditoria-etapa4, num job só
   delas, o auditoria-etapa4-b. Hoje são as do "Vale a pena?" (AuditoriaDoValeAPena.swift): no 7º push do 2b (#165),
   elas levaram 9,0 dos 35,1 min do auditoria-etapa4, e a evolução do 2c soma auditorias a ele. O nome não prende o
   job ao "Vale a pena?". A cena da legenda do gasto por mês ficou no auditoria-etapa4, com as outras do gasto por mês,
   porque usa a máquina delas, o `auditarOGastoPorMes` (Lupa, 13/12). Se o 1º push do 2c medir o auditoria-etapa4 acima
   de 35 min, a auditoria da evolução vem para cá, sem mudar o yml (Lupa, 14/12). A máquina desta classe é a do
   AuditoriaUITests (`AuditoriaDeTela`): o que fica de fora e por quê está lá. As auditorias chegam aqui como
   `extension` desta classe, nos arquivos delas da pasta. */
final class OutrasAuditoriasDaAnaliseUITests: XCTestCase, AuditoriaDeTela {}
