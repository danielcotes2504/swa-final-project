# 8. Evaluación de arquitectura (presentación)

> Proyecto WallPay · [Índice](README.md)

_Estado: borrador del guion. Falta ensayar con cronómetro y construir las diapositivas._

**Formato:** máximo **20 minutos** ante el comité de arquitectura. Dos personas: **A** presenta contexto y drivers; **B** presenta diseño, decisiones y riesgos. Reserva para preguntas aparte de los 20 min.

## 8.1 Estructura y tiempos
| # | Bloque | Min | Quién | Origen |
|---|---|---|---|---|
| 1 | Contexto del problema: negocio, usuarios y requerimientos | 3 | A | Sección 1 |
| 2 | Drivers: metas de negocio, atributos, escenarios, restricciones y preocupaciones | 4 | A | Secciones 2, 3 y 5.2 |
| 3 | Diseño: estilo, C4 hasta componentes | 7 | B | Sección 5 |
| 4 | Decisiones (ADR) | 3 | B | Sección 6 |
| 5 | Análisis de riesgos y cierre | 3 | A | Sección 7 |
| | **Total** | **20** | | |

## 8.2 Guion por diapositiva (13 diapositivas)
| # | Diapositiva | Mensaje que debe quedar | Min |
|---|---|---|---|
| 1 | Portada y agenda | Qué se va a evaluar y en qué orden | 0,5 |
| 2 | El problema | WallPay opera en Curazao con caídas recurrentes y lentitud en los picos; la base de usuarios baja; hay doble cobro por webhooks duplicados | 1 |
| 3 | Usuarios y requerimientos | Quiénes la usan (personas, negocios, agentes, operadores, tenants) y qué hace (RF1 a RF15) | 1,5 |
| 4 | Objetivos de negocio | OB1 a OB5 y cómo cada uno induce un atributo | 1 |
| 5 | Atributos y escenarios | Top 5 (enfocado en disponibilidad) y árbol de utilidad; E1 con su SLA, E2 y E3 con RPM y ley de Little | 2 |
| 6 | Drivers, restricciones y preocupaciones | D1 a D5, R1 a R7 y la preocupación de medir y de no sobrediseñar | 1 |
| 7 | Estilo arquitectónico (ADR-001) | Los 8 estilos frente a 5 criterios derivados de los drivers; por qué basada en servicios y por qué se descartan monolito modular, microservicios, SOA y EDA como estilo único | 2 |
| 8 | C4 nivel 1 y 2 | Contexto y los contenedores; qué hace cada uno | 2 |
| 9 | C4 nivel 3 | Componentes del Servicio de Transacciones (el más crítico) y, en una línea, los demás | 2 |
| 10 | Trazabilidad driver → táctica → elemento | Cómo cada escenario se cumple sobre los diagramas C4 | 1 |
| 11 | ADR | Las decisiones clave: 002, 003 y 006 (el 001 ya se mostró en la diapositiva 7); el resto en el anexo | 3 |
| 12 | Riesgos | Evaluación filtrada (altos) y los 4 temas de riesgo | 2 |
| 13 | Cierre | Qué se cumple, qué queda abierto y los próximos pasos | 1 |

**Anexo (no se proyecta, para preguntas):** los nueve ADR completos, el registro de riesgos, los diagramas de los otros componentes y las alternativas descartadas.

## 8.3 Evaluación de la arquitectura (para defenderla)
La arquitectura se evalúa contra los escenarios. Se resume lo que el comité suele buscar: el árbol de utilidad, los riesgos y no-riesgos, los puntos de sensibilidad y de trade-off.

### Árbol de utilidad
Escala (valor de negocio, riesgo técnico) en H/M/L; se atiende primero lo (H, H).

| Atributo | Escenario | (Negocio, Riesgo) |
|---|---|---|
| Disponibilidad | E1 · falla de la BD del ledger (SLA 99,95%) | (H, H) |
| Desempeño | E2 · contención en el pico | (H, M) |
| Seguridad | E3 · toma de cuenta con ataques automatizados | (H, M) |

### Riesgos y no-riesgos
- **Riesgos:** los de la sección 7 (R-01 a R-15), con los cuatro temas de riesgo.
- **No-riesgos** (decisión buena con su supuesto explícito):
  - Una BD por servicio y ACID local en el ledger: supone que el pago no cruza servicios.
  - Notificaciones fuera de la transacción: supone que un retraso de segundos es aceptable.
  - Validación local del JWT y del step-up token: supone que las llaves de firma se rotan y se distribuyen bien.

### Puntos de sensibilidad
- Número de réplicas y zonas del cómputo → disponibilidad y costo.
- Tamaño de los lotes del Worker y límite de concurrencia → latencia de los pagos.
- Umbrales de las reglas de riesgo → fricción y fraude.
- Vida del token (15 min) → seguridad y fricción.
- Límite de 100 RPM por IP y de 5 intentos por cuenta → seguridad y rechazo de usuarios legítimos.
- SLA de 99,95% → redundancia exigida y costo.

### Puntos de trade-off
| Decisión | Mejora | Empeora |
|---|---|---|
| Business Critical zona redundante (ADR-002) | Disponibilidad y RPO = 0 | Costo |
| Bus y outbox (ADR-003) | Disponibilidad y desempeño del pago | Consistencia inmediata entre servicios y complejidad operativa |
| Step-up (ADR-006) | Seguridad | Experiencia del usuario |
| Base compartida con RLS (ADR-007) | Costo y velocidad de alta | Aislamiento fuerte entre tenants |
| Servicios gruesos (ADR-001) | Simplicidad y costo | Escalado independiente |

## 8.4 Preguntas probables del comité y cómo responderlas
| Pregunta | Respuesta propuesta |
|---|---|
| ¿Por qué ese estilo y no otro? | Se evaluaron los 8 estilos contra 5 criterios derivados de los drivers (ADR-001). Los monolíticos tienen tolerancia a fallos de 1 sobre 5 y tumban todo ante una falla; SOA y microservicios cuestan más y exigen sagas u observabilidad que hoy no existen; EDA como único estilo deja el saldo con consistencia eventual. Basada en servicios es la única que pasa los cinco |
| Con ~900 usuarios, ¿por qué no un monolito modular? | La caída de Notificaciones, de los jobs o de Identidad no debe tumbar los pagos, y la empresa ya reescribe en tres servicios; el costo adicional es moderado. Se revisa con datos medidos |
| ¿Por qué Service Bus y no HTTP o Kafka? | Quita el acoplamiento síncrono que hoy produce caídas en cascada. Un broker gestionado evita operar Kafka; el volumen no lo justifica |
| ¿No es sobrediseño para 900 usuarios? | Cada elemento responde a un escenario; se descartaron Redis, CQRS, Event Sourcing, Cosmos y Fabric por falta de uno. La causa del dolor es la contención, no el volumen |
| ¿Cómo garantiza RPO = 0 y RTO ≤ 60 s? | La réplica síncrona cubre RPO = 0 ante falla de nodo o zona. El RTO se verifica con un failover forzado. Ante la caída de una región, el RPO es mayor que cero (R-01) |
| ¿Qué pasa si CyberSource envía dos veces el webhook? | El inbox deduplica por id de evento y aplica el efecto en la misma transacción del ledger (ADR-004) |
| ¿Por qué disponibilidad y no consistencia? | Ante una partición no se garantizan ambas (CAP) y perseguir las dos es el caso del Vasa. El síntoma que aleja usuarios es la indisponibilidad; la corrección del ledger queda como requisito funcional, y entre servicios se acepta consistencia eventual |
| Si priorizan disponibilidad, ¿por qué réplica síncrona y RPO = 0? | RPO = 0 es perder cero dinero al recuperarse. La réplica síncrona en zonas distintas permite el failover sin pérdida; el costo es algo de latencia en cada escritura |
| ¿De dónde sale el 99,95%? | Es el SLA que define la empresa de desarrollo: ~21,6 min al mes, frente a 60–90 h hoy. Un failover de ≤ 60 s cabe con holgura |
| ¿Cómo dimensionan el ataque de E3? | 1.000 RPM ≈ 16,7 solicitudes/s; con W = 2 s, L = λW ≈ 33 simultáneas frente a menos de 1 en el pico legítimo |
| ¿Y si Identidad está caído? | Los pagos con un JWT vigente siguen (validación local); no se pueden iniciar sesiones ni step-ups nuevos (R-03) |
| ¿Cómo agregan una isla nueva? | Con un alta de datos: tarifas, límites, moneda, idiomas y plantillas, propagados por eventos (ADR-007) |
| ¿Cómo sé que cumple si no miden nada? | Por eso el ADR-009: se instrumenta y se toma una línea base antes del cutover, y las cifras se ajustan con datos |
| ¿Qué es lo más débil de su diseño? | La migración de saldos del legacy (R-09), la región aceptada por el regulador (R-12) y que las cifras aún no están medidas (R-08) |
| ¿Por qué el riesgo de la región no es alto? | Probabilidad baja (1) por la zona redundante, impacto alto (3): 3, medio; se mitiga con DR y un runbook |

## 8.5 Lista de verificación antes de presentar
- [ ] Ensayo con cronómetro: ≤ 20 min.
- [ ] Cada diagrama C4 legible a distancia (mostrar uno por diapositiva y volver a la vista general antes de cambiar de nivel).
- [ ] Confirmar que toda cifra tenga respaldo.
- [ ] Anexo y respuestas de la tabla 8.4 revisados por la pareja.
