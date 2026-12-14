import XCTest

/* As auditorias de acessibilidade da análise (etapa 4, marco 2) que rodam à parte do auditoria-etapa4, num job só
   delas, o auditoria-etapa4-b. Hoje são as do "Vale a pena?" (AuditoriaDoValeAPena.swift): no 7º push do 2b (#165),
   elas levaram 9,0 dos 35,1 min do auditoria-etapa4, e a evolução do 2c soma auditorias a ele. O nome não prende o
   job ao "Vale a pena?": o plano do 2c põe aqui a cena da legenda dos Gráficos, sem mudar o yml. A máquina é a do
   AuditoriaUITests (`AuditoriaDeTela`): o que fica de fora e por quê está lá. As auditorias chegam aqui como
   `extension` desta classe, nos arquivos delas da pasta. */
final class OutrasAuditoriasDaAnaliseUITests: XCTestCase, AuditoriaDeTela {}
