# WallPay: documento de arquitectura

**Proyecto final · Arquitectura de Software · Pontificia Universidad Javeriana**
**Integrantes:** Daniel Cotes · Andrés Gómez
Caso: WallPay, billetera digital de Leeward Fintech Group (nombres enmascarados; los proveedores externos usan su nombre real).

| Recurso | Ubicación |
|---|---|
| Presentación para la sustentación (20 min) | [`presentacion/index.html`](presentacion/index.html) (abrir en el navegador) |
| Diagramas C4 | [`diagramas-c4/`](diagramas-c4/) |
| Modelo C4 en DSL de Structurizr | [`diagramas-c4/workspace.dsl`](diagramas-c4/workspace.dsl) |

## Contenido
1. [Contexto del problema](#1-contexto-del-problema)
2. [Atributos de calidad](#2-atributos-de-calidad)
3. [Escenarios de atributos de calidad](#3-escenarios-de-atributos-de-calidad)
4. [Tácticas y patrones](#4-tácticas-y-patrones)
5. [Diseño de arquitectura (ADD y C4)](#5-diseño-de-arquitectura-add-y-c4)
6. [Decisiones de arquitectura (ADR)](#6-decisiones-de-arquitectura-adr)
7. [Análisis de riesgos](#7-análisis-de-riesgos)
8. [Evaluación de arquitectura](#8-evaluación-de-arquitectura)
- [Anexo. Evolución del trabajo](#anexo-evolución-del-trabajo)

---

# 1. Contexto del problema

## 1.1 Negocio y problema
**WallPay** es una billetera digital y plataforma de pagos móviles de escala regional. Se lanzó hace un año y hoy opera **solo en Curazao**; el plan es desplegarla en otras islas del Caribe. Cada isla es un **tenant** (institución o marca blanca) con sus tarifas, límites, contenido, plantillas y moneda. Opera solo en inglés y agregará idiomas de forma paulatina. Atiende **personas, negocios, comercios y agentes** (puntos físicos que recargan saldo en efectivo y cobran comisión).

**Problema.** WallPay opera sobre un monolito distribuido on-premise:
- Se degrada **todos los días**: las operaciones tardan o se interrumpen a mitad de camino, y empeora los días de pago (15 y 30) y en festividades.
- Sufre **~6 caídas totales al día, de 20 a 30 min cada una**, cuando falla la base de datos o el nodo de cron (reporte del Product Owner).
- Una operación interrumpida deja al usuario sin saber si se cobró; la repite y se alimentan los dobles cobros. Además se procesan webhooks duplicados.
- Cada tenant nuevo exige cambiar código, lo que bloquea la expansión.
- La plataforma **no está instrumentada**: no se mide latencia, disponibilidad ni errores.

La base de usuarios **está disminuyendo**. La empresa tiene en curso una reescritura en .NET 10 con migración a Microsoft Azure.

## 1.2 Objetivos de negocio
| ID | Objetivo | Atributo que induce |
|---|---|---|
| OB1 | Recuperar la confianza del usuario eliminando las caídas recurrentes | Disponibilidad |
| OB2 | Atender los picos de quincena, fin de mes y festividades sin perder transacciones | Desempeño |
| OB3 | Expandirse a nuevas islas o marcas blancas sin cambiar código | Configurabilidad |
| OB4 | Mantener las licencias: KYC/AML y PCI DSS | Seguridad |
| OB5 | Cero dobles cobros y cero saldos descuadrados | Requisito funcional del ledger (RF3), apoyado en disponibilidad (reintentos seguros) |

## 1.3 Usuarios y stakeholders
| Stakeholder | Interés principal |
|---|---|
| Personas (residentes de Curazao, app móvil) | Pagar rápido y confiar en su saldo |
| Negocios y comercios | Cobrar por QR sin fallas y conciliar comisiones |
| Agentes | Recargar en efectivo o tarjeta y cobrar su comisión |
| Operadores de back-office | Revisar KYC, aprobar retiros y dar soporte (RBAC, auditoría) |
| Tenants (instituciones o marcas blancas) | Configurar tarifas, límites, contenido y moneda |
| Regulador (banco central de cada isla) | Cumplimiento, trazabilidad y datos en jurisdicción |
| Dirección de Leeward Fintech Group | Crecer a nuevas islas con costo controlado |
| Equipo de desarrollo y operaciones (con ecosistema en Azure) | Desplegar sin coordinar todos los servicios |

## 1.4 Requerimientos funcionales
El backlog tiene **22 épicas** y **~210 historias**.

| # | Módulo | Resumen |
|---|---|---|
| RF1 | Identidad y seguridad | Login, MFA/OTP, PIN, biometría, dispositivos, sesiones, bloqueo |
| RF2 | Onboarding y KYC | Personas, negocios, comercios y agentes; KYC con Shufti y revisión manual |
| RF3 | Billetera y ledger | Saldo, ledger de doble entrada, montos bloqueados, límites, tarifas y comisiones |
| RF4 | Recarga | Tarjeta (CyberSource), transferencia bancaria con aprobación, agente |
| RF5 | Retiros | A cuenta bancaria con aprobación; reembolso a la tarjeta de origen |
| RF6 | Pagos | P2P con PIN u OTP, QR, solicitudes de pago, programados y recurrentes |
| RF7 | Contactos y grupos | Descubrimiento, favoritos, invitaciones, grupos |
| RF8 | Alcancías | Subcuentas propias o compartidas con contribuciones y retiro |
| RF9 | Notificaciones | Push, email, SMS (Twilio) e in-app; plantillas por tenant y preferencias |
| RF10 | Back-office | Dashboards, clientes, colas de KYC, operaciones, RBAC, auditoría, soporte |
| RF11 | Reportes y conciliación | Reportes operativos y financieros, exportes, comisiones |
| RF12 | Configuración y multi-tenant | Alta de islas, tarifas, límites, feature flags, mantenimiento |
| RF13 | Integraciones | CyberSource, Shufti, Twilio, email y webhooks |
| RF14 | Futuro | Cuentas de negocio multiusuario, checkout unificado, pay-through wallet |
| RF15 | Migración de datos | Del legacy (Laravel): mapeo, validación, conciliación y cutover |

Las tarifas son configurables (porcentual o fija, con tope por comercio) en 8 tipos de transacción: recarga con tarjeta (PL), wallet a wallet/QR (WW), retiro o reembolso (WD), recarga manual por banco (MF), comisión de comercio (MC), solicitud de pago (REQ), transferencia bancaria directa (DBT) y alcancía (SJ).

## 1.5 Restricciones
| ID | Restricción | Tipo |
|---|---|---|
| R1 | Migración a la nube en **Microsoft Azure** | Técnica / organizacional |
| R1a | Datos de pago y KYC en una región aceptada por el regulador de cada isla | Regulatoria |
| R2 | .NET 10, SQL Server, React Router 8 | Técnica |
| R3 | Proveedores fijos: CyberSource (tarjetas, 3DS), Shufti (KYC), Twilio (SMS/OTP) | Contractual |
| R4 | Migración desde Laravel con cutover controlado | Proyecto |
| R5 | Idiomas agregados sin cambiar código; moneda por tenant | Negocio |
| R6 | Conectividad variable en el Caribe: tolerar red degradada (hipótesis por medir) | Entorno |
| R7 | **SLA de 99,95% de disponibilidad mensual** del flujo de pagos (~21,6 min de caída no planificada) | Organizacional |

## 1.6 Métricas de uso
| Métrica | Valor |
|---|---|
| Tenants activos | 1 (Curazao) |
| Usuarios finales | ~900, en descenso |
| Caídas del servicio | ~6 al día de 20–30 min (2–3 h diarias; reporte del PO) |
| Lentitud | Diaria; se agrava los días 15 y 30 (mediodía) y en diciembre y Carnaval |
| Webhooks duplicados o perdidos | Detectados por reclamos de doble cobro y en la conciliación |
| Rate limit actual del gateway | 100 solicitudes por minuto por IP |
| Vida del token de acceso | 24 h |
| Caché de plantillas de notificación | 60 s por tenant |
| **No se mide** | Latencia (servidor y cliente), disponibilidad, errores, operaciones en estado incierto, reintentos, volumen transaccional |

---

# 2. Atributos de calidad

**Criterio:** una característica de arquitectura (a) especifica una consideración de diseño ajena al dominio, (b) influye en la estructura y (c) es crítica para el éxito. La lista se mantiene lo más corta posible.

## 2.1 Explícitos
| Fuente | Característica |
|---|---|
| RF1, RF2 | Seguridad (autenticación y autorización) |
| RF10, RF11 | Auditabilidad |
| RF3, RF11 | Consistencia |
| RF12 | Configurabilidad por tenant |
| RF9, RF12, R5 | Localización |
| RF13 | Interoperabilidad |
| R1, R1a | *Zone-based availability* y *Region-based privacy and security* (cloud) |
| RF15 | Reemplazabilidad |

## 2.2 Implícitos
| Característica | De dónde se deduce |
|---|---|
| Disponibilidad | Caídas diarias que erosionan la confianza; en una billetera se da por hecha |
| Desempeño | Lentitud diaria y en los picos |
| Escalabilidad y elasticidad | Picos periódicos y expansión a otras islas |
| Tolerancia a fallas | Caídas totales cuando falla la BD o el nodo de cron |
| Recuperabilidad | Un solo datacenter y BD sin réplica |
| Observabilidad | No se mide nada |
| Desplegabilidad | Despliegues coordinados entre servicios |
| Factibilidad (costo y tiempo) | Restricción de todo proyecto |

## 2.3 Los 5 más importantes
| # | Característica | Tipo | Objetivo | Por qué | Escenario |
|---|---|---|---|---|---|
| 1 | **Disponibilidad** | Implícita | OB1 | Una billetera caída devuelve al usuario al efectivo | E1 |
| 2 | **Desempeño** | Implícita | OB2 | La degradación coincide con el momento de mayor valor | E2 |
| 3 | **Seguridad** | Explícita | OB4 | Una brecha implica sanciones y pérdida de la licencia | E3 |
| 4 | **Configurabilidad multi-tenant** | Explícita | OB3 | Cada isla nueva cuesta cambios de código | — |
| 5 | **Observabilidad** | Implícita | OB1, OB2 | Sin medición no se puede verificar el SLA ni los escenarios | — |

> **Enfoque en disponibilidad.** Según el teorema CAP, ante una partición de red no se pueden garantizar a la vez disponibilidad y consistencia. WallPay prioriza la disponibilidad, que es el síntoma que aleja a los usuarios. La corrección del ledger sigue siendo un requisito funcional (RF3).

**Otras consideradas:** consistencia, escalabilidad, auditabilidad, interoperabilidad, desplegabilidad, localización y usabilidad.

**Trade-offs del top 5:**
- **Seguridad ↔ desempeño:** step-up, cifrado y validación de tokens agregan latencia.
- **Disponibilidad ↔ consistencia:** entre servicios se acepta consistencia eventual; el asiento del ledger es transacción local.
- **Observabilidad ↔ costo y desempeño:** instrumentar cuesta ingesta y trabajo.
- **Configurabilidad ↔ desempeño y seguridad:** la base compartida trae *noisy neighbor* y riesgo de fuga entre tenants.

---

# 3. Escenarios de atributos de calidad

## 3.1 Mini árbol de utilidad (valor de negocio, riesgo técnico)
| Atributo | Refinamiento | Escenario | (Negocio, Riesgo) |
|---|---|---|---|
| Disponibilidad | Falla de la BD del ledger | E1 | (H, H) |
| Desempeño | Contención en la carga pico | E2 | (H, M) |
| Seguridad | Toma de cuenta | E3 | (H, M) |
| Configurabilidad | Alta de una isla nueva | — | (H, M) |
| Observabilidad | Medir disponibilidad, latencia y errores | — | (H, L) |

## E1 · Disponibilidad
_En la hora pico de un día de pago se cae el nodo primario de la BD del ledger. El sistema detecta la falla, promueve una réplica y sigue procesando pagos sin perder ni duplicar transacciones._

| Parte | Detalle |
|---|---|
| Fuente | Interna: falla de hardware o software del servidor de base de datos |
| Estímulo | Caída (*crash*) del nodo primario de la BD del ledger |
| Artefacto | BD del ledger del servicio de Transacciones |
| Ambiente | Operación normal, hora pico de un día de pago |
| Respuesta | Detecta la falla, la enmascara al usuario reintentando las solicitudes en curso, opera sobre la réplica e informa al operador |
| Medida | **Disponibilidad ≥ 99,95% mensual** · detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 en transacciones confirmadas · 0 cobros duplicados · ≤ 0,5% de solicitudes fallidas en el failover |

El SLA se calcula sobre caídas no planificadas: ~21,6 min al mes, frente a las 60–90 h que hoy se estiman (~88–92%).

## E2 · Desempeño
_Al mediodía de una quincena llegan ~150 transferencias, pagos QR y recargas en 5 min mientras corre el batch de recurrentes. El sistema las atiende todas y difiere el trabajo no crítico._

| Parte | Detalle |
|---|---|
| Fuente | Externa: usuarios móviles autenticados |
| Estímulo | Llegada periódica de **~150 transacciones en 5 min** |
| Artefacto | Flujo de pago: API Gateway → Transacciones → ledger |
| Ambiente | Carga pico (día 15 o 30 al mediodía, o festividades), con el batch activo sobre la misma BD |
| Respuesta | Autoriza o rechaza cada pago y lo prioriza sobre las tareas diferibles |
| Medida | p95 ≤ 1,5 s y p99 ≤ 3 s · 100% atendidas · 0 fallidas o perdidas · 0 caídas · trabajo diferido en ≤ 15 min |

La causa de la lentitud no es el volumen sino la **contención** (llamadas síncronas en cadena y batch sobre la misma BD). La cifra se validará al instrumentar la plataforma.

## E3 · Seguridad
_Un atacante con credenciales robadas lanza de noche intentos automatizados desde dispositivos nuevos para vaciar cuentas. El sistema detecta el ataque, exige verificación, retiene las transferencias y sigue atendiendo a los usuarios legítimos._

| Parte | Detalle |
|---|---|
| Fuente | Humano externo no identificado, con credenciales robadas (phishing o SIM swap) y automatización |
| Estímulo | Intentos no autorizados de acceso y transferencia a un beneficiario nuevo, hasta **1.000 solicitudes por minuto (RPM)** desde 10 IP |
| Artefacto | API Gateway, servicio de Identidad y servicio de Transacciones |
| Ambiente | En línea y totalmente operativo, de 00:00 a 05:00 |
| Respuesta | Detecta el patrón, autentica con un segundo factor que no es SMS, retiene la transferencia, restringe el acceso, notifica al titular y registra cada intento |
| Medida | Detección < 2 s · ≤ 100 RPM por IP y ≤ 5 intentos fallidos por cuenta por minuto · 100% de transferencias desde dispositivos nuevos con verificación · 0 fondos transferidos sin verificar · notificación < 30 s · 100% de intentos registrados de forma inmutable · pagos legítimos con p95 ≤ 1,5 s |

**Dimensionamiento (ley de Little, L = λ × W):**

| Carga | λ | W | L |
|---|---|---|---|
| Pagos legítimos en el pico (E2) | 0,5 solicitudes/s | 1,5 s | ≈ 0,75 simultáneas |
| Ataque admitido en el peor caso | ≈ 16,7 solicitudes/s | 2 s | ≈ 33 simultáneas |

La evaluación de riesgo debe sostener **al menos 35 evaluaciones simultáneas**. Un ataque repartido en más IP crece linealmente, por eso se necesita además la restricción **por cuenta**.

---

# 4. Tácticas y patrones

## 4.1 E1 · Disponibilidad
| Táctica (rama) | Uso en WallPay |
|---|---|
| Monitor (detectar fallas) | Azure Monitor y sondeos vigilan BD, réplicas y colas y avisan al operador |
| Heartbeat (detectar fallas) | La BD y las réplicas emiten su señal de salud cada pocos segundos |
| Redundant Spare (recuperarse) | Réplica síncrona del ledger en otra zona con failover automático; ≥ 2 réplicas por servicio |
| Retry (recuperarse) | Reintento con backoff y la misma Idempotency-Key |
| Graceful Degradation (recuperarse) | Si falla CyberSource solo se suspenden las recargas con tarjeta |
| Removal from Service (prevenir) | La réplica que no responde sale del balanceo y se reinicia |
| Transactions (prevenir) | Asiento del ledger y evento a publicar en una transacción local ACID |

**Patrones:** Redundant Spare en caliente (la alternativa más cara, pero la única que cabe en el SLA) · Circuit Breaker hacia los proveedores (hay que calibrar umbrales) · Transactional Outbox e Idempotency Key.

## 4.2 E2 · Desempeño
| Táctica (rama) | Uso en WallPay |
|---|---|
| Manage Work Requests (controlar demanda) | El Gateway admite hasta 100 RPM por IP |
| Limit Event Response (controlar demanda) | El Worker procesa recurrentes a un ritmo máximo |
| Prioritize Events (controlar demanda) | Primero pagos y recargas; después lo diferible |
| Maintain Multiple Copies of Computations (gestionar recursos) | ≥ 2 réplicas del servicio de Transacciones |
| Maintain Multiple Copies of Data (gestionar recursos) | Reportes en la réplica legible; configuración en caché local |
| Schedule Resources (gestionar recursos) | Lotes pequeños con concurrencia limitada que ceden ante los pagos |
| Bound Queue Sizes (gestionar recursos) | Cola acotada del Worker; lo que no cabe sigue pendiente en la BD |

**Patrones:** Throttling (un límite mal puesto rechaza tráfico legítimo, p. ej. agentes tras una misma IP) · Load Balancer (debe estar replicado) · Worker con Competing Consumers (lo diferido puede tardar más). **Increase Resources** no es la respuesta principal porque no elimina la contención.

## 4.3 E3 · Seguridad
| Táctica (rama) | Uso en WallPay |
|---|---|
| Detect Intrusion (detectar) | Reglas sobre dispositivo y beneficiario nuevos, monto, hora y velocidad |
| Detect Service Denial (detectar) | Alerta cuando las RPM superan el perfil normal |
| Identify Actors (resistir) | Usuario, dispositivo vinculado e IP en cada solicitud |
| Authenticate Actors (resistir) | Step-up con segundo factor ligado al dispositivo, no SMS |
| Limit Access (resistir) | Solo el Gateway es público; 100 RPM por IP |
| Restrict Login (reaccionar) | 5 intentos fallidos en 1 min restringen la cuenta |
| Revoke Access (reaccionar) | Retiene la transferencia y revoca sesiones; JWT de 15 min |
| Inform Actors (reaccionar) | Notifica al titular y alerta a back-office |
| Audit (recuperarse) | Registro append-only de cada intento |
| Nonrepudiation (recuperarse) | Token de step-up firmado y ligado a la operación |

**Patrones:** Security Gateway (posible punto único de falla, por eso se replica) · Step-up authentication con device binding (falsos positivos y recuperación de cuenta más compleja).

**Cruces entre escenarios:** el límite por IP sirve a E2 y E3; las réplicas, a E1 y E2; el step-up y la detección consumen parte del presupuesto de latencia de E2.

---

# 5. Diseño de arquitectura (ADD y C4)

- **Propósito:** definir la arquitectura **TO-BE recomendada** para operar en Curazao cumpliendo el SLA, lista para sumar islas sin cambiar código.
- **Tipo de diseño:** *brownfield*. Conserva de la reescritura en curso los servicios de dominio, SQL Server y React Router 8; cambia la comunicación síncrona entre servicios, el trabajo diferido sobre la base de los pagos y las notificaciones dentro de la transacción.
- Los servicios de Azure son una propuesta del equipo.

## 5.1 Drivers
| ID | Driver | Objetivo | Escenario | Medida clave |
|---|---|---|---|---|
| D1 | Disponibilidad ante la falla de la BD del ledger | OB1 | E1 | SLA ≥ 99,95% · detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 |
| D2 | Desempeño bajo contención en el pico | OB2 | E2 | p95 ≤ 1,5 s · p99 ≤ 3 s · 0 perdidas |
| D3 | Seguridad ante toma de cuenta | OB4 | E3 | Detección < 2 s · límites por IP y cuenta · 0 fondos sin verificar |
| D4 | Configurabilidad multi-tenant | OB3 | — | 0 cambios de código y despliegues; isla operando en ≤ 1 día; configuración en ≤ 60 s |
| D5 | Observabilidad | OB1, OB2 | — | 100% de solicitudes con id de correlación · alerta ≤ 1 min · línea base antes del cutover |

- **Funcionalidad primaria:** RF2, RF3, RF4, RF6, RF12 y RF13.
- **Restricciones:** R1–R7.
- **Preocupaciones:** medir lo que hoy no se mide; complejidad proporcional a ~900 usuarios; capacidad del equipo para outbox, idempotencia y mensajería; costo de Azure con usuarios en descenso.

## 5.2 Estilo arquitectónico
**Arquitectura basada en servicios**: pocos servicios de dominio de grano grueso detrás de un API Gateway, con **una base por dominio** y **mensajería de tipo broker** solo para integrar y notificar. Se compararon nueve estilos contra cinco criterios (ver [ADR-001](#adr-001-arquitectura-basada-en-servicios)).

## 5.3 Iteraciones ADD
| It. | Objetivo | Elementos refinados | Conceptos de diseño | Instanciación e interfaces | ADR | Análisis |
|---|---|---|---|---|---|---|
| 0 | Estructura general (todos los drivers) | Sistema completo | Basada en servicios, API Gateway, base por servicio, broker, componentes gestionados | Identidad, Clientes y Tenants, Transacciones (+ Worker), Notificaciones, Gateway y bus. JSON/HTTPS, SQL, eventos AMQP; las alcancías pasan a Transacciones | 001, 008 | Cada driver se refina en su iteración |
| 1 | D1: detectar ≤ 10 s, recuperar ≤ 60 s, RPO = 0 | BD del Ledger, cómputo, recepción de solicitudes y webhooks | Tácticas de 4.1; Redundant Spare, Circuit Breaker, Retry, Outbox/Inbox, Idempotency Key | Azure SQL Business Critical zona redundante, ≥ 2 réplicas en zonas distintas, región secundaria asíncrona; Idempotency Filter, Webhook Inbox, Ledger Module; cabecera Idempotency-Key y señal de salud | 002, 003, 004, 008 | Cubre nodo y zona; la caída de una región deja RPO > 0 |
| 2 | D2: p95 ≤ 1,5 s con el batch activo | Gateway, Transacciones, BD del Ledger, Notificaciones | Tácticas de 4.2; Throttling, Load Balancer, Competing Consumers | Worker a baja prioridad, notificaciones por el bus, reportes en réplica legible, el pago no llama a otros servicios | 003, 005 | Alcanzable al eliminar la causa; hay que medirlo |
| 3 | D3: detectar < 2 s e impedir salida de dinero | Gateway, Identidad, Transacciones | Tácticas de 4.3; Security Gateway, step-up y device binding | Account Protection, Step-up Challenge Service y Device Registry; Risk & Limits Evaluator decide con datos locales; *step-up token* firmado en la solicitud de pago | 006 | Quedan ataque muy distribuido y dispositivo robado desbloqueado |
| 4 | D4: isla nueva solo con datos, propagada ≤ 60 s | Clientes y Tenants, Transacciones, Notificaciones | Configuración externalizada y versionada por tenant, *feature flags*, `tenant_id` con seguridad a nivel de fila | Tenant Configuration Module (fuente de verdad) y Tenant Config Cache; evento de cambio por outbox | 007 | Riesgo: fuga entre tenants |
| 5 | D5: medir el SLA y E1–E3 | Todos los contenedores | Trazas, métricas y logs con id de correlación | OpenTelemetry (OTLP) hacia Azure Monitor / Application Insights; paneles y alertas | 009 | Condición para verificar los demás; falta la línea base |

## 5.4 Conceptos considerados y descartados
Ningún elemento se justifica por volumen, solo por un escenario.

| Concepto | Por qué no |
|---|---|
| Redis | Idempotency keys y límites caben en SQL y en el Gateway |
| CQRS con persistencia políglota | Separar el trabajo diferido y la réplica legible basta; CQRS suma consistencia eventual en el saldo |
| Event Sourcing del ledger | El ledger append-only ya da trazabilidad |
| Cosmos DB y almacén analítico (Fabric) | Sin escenario; la réplica legible cubre los reportes |
| Kafka o RabbitMQ autoadministrados | Operarlos cuesta más que el volumen que se mueve |
| Saga entre servicios | El pago es ACID dentro de un servicio |
| Microservicios finos (Ledger y Payments separados) | Rompen la transacción local y suben el costo |
| Base de datos por tenant | Costo sin beneficio con una sola isla |

## 5.5 Arquitectura refinada (modelo C4)

### Nivel 1 · Contexto
![Contexto](diagramas-c4/01-contexto.png)

WallPay lo usan personas, negocios, agentes y operadores de back-office. Depende de CyberSource, Shufti, Twilio y proveedores de email y push.

### Nivel 2 · Contenedores
![Contenedores](diagramas-c4/02-contenedores.png)

| Contenedor | Responsabilidad | Driver |
|---|---|---|
| App móvil y portal de administración | Interfaces de usuario y back-office | — |
| API Gateway | Entrada única, rate limiting, validación de JWT, webhooks | D1, D2, D3 |
| Servicio de Identidad + BD | Autenticación, dispositivos, tokens, step-up, auditoría | D3 |
| Servicio de Clientes y Tenants + BD | Onboarding, KYC, contactos, configuración, back-office | D4 |
| Servicio de Transacciones (API) + BD del Ledger | Ruta crítica de pagos y ledger | D1, D2, D3 |
| Worker de Transacciones | Recurrentes, conciliación, reportes y relay del outbox | D2 |
| Servicio de Notificaciones + BD | Push, email y SMS fuera de la transacción | D1, D2 |
| Bus de mensajes | Integración asíncrona con outbox e inbox | D1, D2 |

### Nivel 3 · Componentes
**Servicio de Transacciones (API)**
![Componentes de Transacciones](diagramas-c4/03-componentes-transacciones.png)

**Worker de Transacciones**
![Componentes del Worker](diagramas-c4/04-componentes-worker.png)

**Servicio de Identidad**
![Componentes de Identidad](diagramas-c4/05-componentes-identidad.png)

**Servicio de Clientes y Tenants**
![Componentes de Clientes y Tenants](diagramas-c4/06-componentes-clientes.png)

**Servicio de Notificaciones**
![Componentes de Notificaciones](diagramas-c4/07-componentes-notificaciones.png)

## 5.6 Trazabilidad
| Driver | Elementos que lo cumplen | ADR | Riesgos |
|---|---|---|---|
| D1 | BD zona redundante, ≥ 2 réplicas, Circuit Breaker, Idempotency Filter, Webhook Inbox, Outbox, región DR | 002, 003, 004, 008 | R-01, R-02, R-03, R-07, R-11 |
| D2 | Worker, bus, réplica legible, caché de configuración, rate limiting | 003, 005 | R-04, R-08 |
| D3 | Gateway con límites, Account Protection, Step-up, Device Registry, auditoría | 006 | R-05, R-06, R-13 |
| D4 | Tenant Configuration Module, caché por evento, RLS | 007 | R-10 |
| D5 | OpenTelemetry, paneles y alertas | 009 | R-08 |

**Por verificar:** un ejercicio de failover (E1) y una prueba de carga (E2).

---

# 6. Decisiones de arquitectura (ADR)

Nueve decisiones, todas en estado **Propuesto**. Autor: equipo del proyecto. Fecha: 2026-11-30. Aprobación: pendiente.

## ADR-001. Arquitectura basada en servicios
**Título:** arquitectura basada en servicios con cuatro servicios de dominio y un broker de mensajes.
**Estado:** Propuesto.

**Contexto.** La plataforma actual es un monolito distribuido y la empresa ya reescribe en .NET 10 con tres servicios. El estilo condiciona cómo se aíslan las fallas, dónde compiten los pagos, si el pago puede ser transacción local y cuánto cuesta operar.

| Criterio | Driver | Exigencia |
|---|---|---|
| C1 Tolerancia a fallos | D1 | La caída de notificaciones, jobs o identidad no tumba los pagos (mínimo 3 de 5) |
| C2 Capacidad de respuesta | D2 | Los pagos no se serializan detrás de trabajo diferido o cadenas síncronas |
| C3 Transacción local | RF3, D1 | Pago ACID sin sagas |
| C4 Desplegabilidad y evolutividad | D4 | Desplegar y evolucionar por partes |
| C5 Costo y simplicidad | Preocupaciones | Costo máximo moderado ($$) |

**Cuantos de arquitectura:** Transacciones con su Worker y BD (disponibilidad, desempeño, corrección), Identidad (seguridad), Clientes y Tenants (configurabilidad) y Notificaciones (tolera retraso; su falla debe aislarse). Con características distintas se justifica distribuir.

**Alternativas** (calificación de 1 a 5):

| Estilo | Costo | Simplicidad | Tolerancia a fallos | Respuesta | Desplegabilidad | Evolutividad | Veredicto |
|---|---|---|---|---|---|---|---|
| Capas | $ | 5 | 1 | 3 | 1 | 1 | ✗ C1 y C4 |
| Monolito modular | $ | 5 | 1 | 3 | 2 | 2 | ✗ C1 (plan de contingencia) |
| Microkernel | $ | 4 | 1 | 3 | 3 | 3 | ✗ C1; la variación por isla son datos |
| Tuberías y filtros | $ | 4 | 1 | 3 | 2 | 3 | ✗ no encaja con un flujo interactivo |
| **Basada en servicios** | **$$** | **3** | **3** | **3** | **4** | **4** | ✓ única que cumple C1–C5 |
| SOA | $$$$ | 1 | 3 | 2 | 1 | 1 | ✗ C5; acopla despliegues |
| Microservicios | $$$$$ | 1 | 5 | 2 | 5 | 5 | ✗ C3 y C5; sagas y plataforma que no existe |
| Basada en eventos | $$$ | 2 | 5 | 5 | 3 | 5 | ✗ como estilo único: saldo con consistencia eventual |
| Basada en espacio | $$$$$ | 1 | 3 | 5 | 3 | 3 | ✗ C5; pensada para picos extremos |

**Decisión.** Usaremos una arquitectura basada en servicios (Identidad, Clientes y Tenants, Transacciones y Notificaciones), una base por servicio, API Gateway y broker solo para integrar y notificar. Se prefiere una base por dominio a la compartida habitual del estilo, que sería punto común de falla y contención. Transacciones conserva ledger, tarifas, pagos y alcancías para que el pago sea **transacción local**.
**Justificación:** cumple D1 y D2 con el menor costo, reaprovecha los servicios en construcción y aísla fallas sin la complejidad de los microservicios.

**Consecuencias.** (+) Notificaciones o Identidad caídas no tumban la ruta de pagos; camino evolutivo hacia microservicios selectivos. (−) Los servicios gruesos escalan en bloque; se necesitan pruebas de contrato; Transacciones puede volverse un nuevo monolito; el híbrido tiene más piezas.
**Cumplimiento.** Prueba de arquitectura en el pipeline que impida leer la base de otro servicio; revisión de diseño ante cada servicio nuevo.
**Notas.** Se revisa si hay evidencia medida de que un servicio debe escalar o desplegarse aparte.

## ADR-002. Azure SQL Business Critical zona redundante para el ledger
**Estado:** Propuesto.
**Contexto.** E1 exige RPO = 0 y recuperación ≤ 60 s; hoy no hay réplica. Alternativas: SQL Server en máquinas virtuales (el equipo opera el failover), Azure SQL General Purpose (sin réplica síncrona legible), **Business Critical**, Cosmos DB (sin escenario ni modelo relacional).
**Decisión.** Usaremos Azure SQL Database Business Critical zona redundante: réplicas síncronas, failover automático y secundaria legible para reportes; réplica asíncrona en otra región para DR. Los demás servicios usan un nivel más económico, también zona redundante.
**Consecuencias.** (+) Cubre nodo y zona sin código propio; reportes sin competir. (−) Mayor costo; RPO entre regiones > 0; el RTO debe confirmarse.
**Cumplimiento.** Failover forzado en preproducción y luego trimestral; alerta por retraso de réplica.
**Notas.** Los niveles dependen de la región elegida (R1a).

## ADR-003. Azure Service Bus con outbox e inbox
**Estado:** Propuesto.
**Contexto.** Hoy hay push HTTP con reintentos y notificaciones dentro de la transacción. Alternativas: HTTP síncrono (fallas en cascada), Kafka o RabbitMQ autoadministrados (operación excesiva), **broker gestionado** con outbox e inbox.
**Decisión.** Usaremos Azure Service Bus, con Transactional Outbox en cada productor e inbox idempotente en cada consumidor. Notificaciones y configuración de tenants viajan fuera del camino del pago.
**Consecuencias.** (+) La caída de un consumidor o proveedor no afecta el pago; entrega al menos una vez. (−) Consistencia eventual (meta ≤ 60 s); más piezas que monitorear; el nivel zona redundante puede ser más caro; consumidores idempotentes.
**Cumplimiento.** Prueba de contrato por evento; un mensaje duplicado produce un solo efecto; alertas por profundidad de cola y mensajes fallidos.
**Notas.** Descarta por ahora Kafka.

## ADR-004. Idempotencia y ledger de doble entrada append-only
**Estado:** Propuesto.
**Contexto.** Webhooks duplicados y reintentos (por failover o red móvil cortada) producen dobles cobros. Alternativas: bloqueos o transacciones distribuidas (caros y frágiles), saga (innecesaria si el pago no cruza servicios), **idempotencia + inbox + ledger inmutable**.
**Decisión.** Exigiremos Idempotency-Key en toda operación que mueva dinero, deduplicaremos webhooks en un inbox y aplicaremos su efecto en la misma transacción local. Ledger de doble entrada append-only. Una solicitud repetida devuelve el primer resultado y se puede consultar el estado por clave (confirmada, pendiente, fallida). La app reutiliza la clave y consulta antes de pedir que se repita. Claves conservadas ≥ 24 h.
**Consecuencias.** (+) 0 dobles cobros, estado conocido y trazabilidad. (−) Tablas que requieren depuración; máquina de estados para webhooks fuera de orden; la app debe manejar la clave.
**Cumplimiento.** N entregas del mismo webhook producen un asiento; nadie hace UPDATE o DELETE sobre asientos; prueba de reintento tras corte simulado; conciliación diaria.

## ADR-005. Trabajo diferido en un Worker a baja prioridad
**Estado:** Propuesto.
**Contexto.** Recurrentes, contribuciones y reportes corren como cron en un nodo y compiten con los pagos. Alternativas: escalar base y cómputo (no ataca la causa), Redis y CQRS (sin escenario), **separar el trabajo diferido**.
**Decisión.** Moveremos el trabajo a un Worker con líder único por *lease*, lotes pequeños que ceden ante los pagos y reportes en la réplica legible. La API de pagos tiene rate limiting y no llama a otros servicios durante el pago.
**Consecuencias.** (+) El batch no compite ni depende de un nodo único. (−) Lo diferido puede tardar más (≤ 15 min); Worker y API comparten la BD del ledger (R-04).
**Cumplimiento.** Prueba de carga con la ráfaga de E2 y el batch activo; alerta si el lote supera su ventana.
**Notas.** Redis o CQRS se evalúan solo si la medición muestra contención residual.

## ADR-006. Step-up sin SMS, límites de intentos y tokens cortos
**Estado:** Propuesto.
**Contexto.** E3: credenciales robadas, hasta 1.000 RPM desde 10 IP; hoy los tokens duran 24 h y el SMS no protege ante SIM swap. Alternativas: OTP por SMS, token de 24 h sin refuerzo, **step-up ligado al dispositivo con JWT de 15 min**.
**Decisión.** Usaremos step-up con segundo factor ligado a un dispositivo registrado en operaciones de riesgo. Identidad firma un *step-up token* que Transacciones valida sin llamar a Identidad. JWT de 15 min con refresh rotable; 100 RPM por IP en el Gateway y restricción tras 5 intentos fallidos por cuenta en 1 min.
**Consecuencias.** (+) Sin el dispositivo no se mueven fondos; menor ventana de ataque. (−) Fricción y falsos positivos (R-05); recuperación de cuenta más compleja; la app debe soportar el segundo factor (Twilio queda para enrolamiento y recuperación).
**Cumplimiento.** Una transferencia desde un dispositivo no vinculado sin *step-up token* siempre se rechaza; revisión de falsos positivos; auditoría inmutable.
**Notas.** La tecnología del segundo factor se define con el equipo móvil.

## ADR-007. Multi-tenancy en base compartida con RLS y configuración por evento
**Estado:** Propuesto.
**Contexto.** Cada isla tiene configuración propia y hoy cada tenant exige código. Alternativas: base por tenant (costo sin beneficio hoy), esquema por tenant (difícil de migrar), **base compartida con `tenant_id`**.
**Decisión.** Usaremos base compartida con `tenant_id`, filtro global en el ORM y seguridad a nivel de fila (RLS). La configuración son datos versionados en Clientes y Tenants, propagados por el bus a cachés locales.
**Consecuencias.** (+) Isla nueva sin código ni despliegue; doble barrera de aislamiento. (−) *Noisy neighbor*, pequeño costo del RLS y configuración con retraso (≤ 60 s).
**Cumplimiento.** Prueba de lectura cruzada entre tenants que debe fallar; alta de un tenant de ejemplo solo con datos.
**Notas.** Se revisa si un tenant supera un umbral de carga o su regulador lo pide.

## ADR-008. Azure Container Apps con ≥ 2 réplicas en zonas distintas
**Estado:** Propuesto.
**Contexto.** R1 fija Azure; migrar con una sola instancia conserva los puntos únicos de falla. Alternativas: *lift-and-shift*, AKS (carga operativa no justificada), **Container Apps**.
**Decisión.** Usaremos Azure Container Apps zona redundante, con ≥ 2 réplicas por servicio, sondeos de salud y escalado por carga.
**Consecuencias.** (+) Redundancia y retiro automático de réplicas dañadas. (−) Duplica el costo mínimo de cómputo; dependencia del proveedor (mitigada con contenedores estándar).
**Cumplimiento.** Despliegue como código que declare ≥ 2 réplicas; prueba que baja una réplica.
**Notas.** Región por definir con el regulador.

## ADR-009. Observabilidad con OpenTelemetry y Azure Monitor
**Estado:** Propuesto.
**Contexto.** Sin medición no se verifica el SLA ni los escenarios. Alternativas: no instrumentar, herramienta propietaria (acopla el código), **OpenTelemetry**.
**Decisión.** Instrumentaremos todos los servicios con OpenTelemetry y exportaremos a Azure Monitor / Application Insights, con paneles, alertas y línea base antes del cutover.
**Consecuencias.** (+) Medidas verificables, correlación y neutralidad. (−) Costo de ingesta, trabajo por servicio y cuidado con datos sensibles.
**Cumplimiento.** Toda solicitud lleva id de correlación; panel de E1–E3 con alertas; revisión mensual.

---

# 7. Análisis de riesgos

## 7.1 Método
Solo se registran riesgos (inciertos y futuros), no problemas ya ocurridos. Calificación = probabilidad × impacto, cada uno de 1 a 3.

| Impacto \ Probabilidad | Baja (1) | Media (2) | Alta (3) |
|---|---|---|---|
| **Bajo (1)** | 1 | 2 | 3 |
| **Medio (2)** | 2 | 4 | 6 |
| **Alto (3)** | 3 | 6 | 9 |

**1–2 bajo · 3–4 medio · 6–9 alto.** El apetito de riesgo lo define el negocio; se propone mitigar todo riesgo medio o alto.

## 7.2 Registro de riesgos y mitigación
**Residual:** calificación esperada tras mitigar.

| ID | Riesgo (driver · componente) | P×I | Nivel | Estrategia y acción | Verificación | ADR · Dueño · Costo | Residual |
|---|---|---|---|---|---|---|---|
| R-01 | La caída de una región deja RPO > 0 sin RTO definido y rompe el SLA (D1 · BD del Ledger) | 1×3=3 | Medio | Mitigar: failover group a región secundaria, RTO/RPO acordado y runbook | Simulacro semestral de DR | 002 · Líder de plataforma · Medio | 2 |
| R-02 | El bus no es zona redundante o se cae (D1 · Bus) | 2×2=4 | Medio | Transferir y mitigar: nivel zona redundante; el outbox retiene y reintenta | Apagar el bus sin perder eventos | 003 · Líder de plataforma · Medio | 2 |
| R-03 | Identidad no disponible: no hay login ni step-up (D1/D3 · Identidad) | 2×2=4 | Medio | Mitigar: ≥ 2 réplicas; validación local del JWT | Bajar Identidad y medir pagos en curso | 006, 008 · Tech lead · Bajo | 2 |
| R-04 | La contención persiste por la BD compartida entre Worker y API (D2 · Transacciones) | 2×2=4 | Medio | Mitigar: lotes pequeños, réplica legible, alerta de retraso | Prueba de carga de E2 | 005, 009 · Arquitecto · Bajo | 2 |
| R-05 | Reglas de riesgo mal calibradas (D3 · Risk & Limits) | 2×2=4 | Medio | Mitigar: modo sombra antes de bloquear | Falsos positivos revisados cada mes | 006 · Líder de seguridad · Bajo | 2 |
| R-06 | Dispositivo robado y desbloqueado supera el step-up (D3 · Identidad) | 2×3=6 | Alto | Mitigar: biometría, revocación remota, aviso de alta de dispositivo | Operación sin biometría rechazada | 006 · Líder de seguridad · Medio | 3 |
| R-07 | Reintento en failover o webhook fuera de orden deja un pago sin estado definitivo (D1 · Webhook Inbox) | 2×3=6 | Alto | Mitigar: máquina de estados y conciliación | Eventos permutados; conciliación diaria | 004 · Tech lead · Medio | 3 |
| R-08 | SLA y escenarios sin línea base para verificarse (D5 · Transversal) | 3×2=6 | Alto | Mitigar: instrumentar y medir antes del cutover | Panel de E1–E3 | 009 · Arquitecto · Bajo | 2 |
| R-09 | La migración y el cutover descuadran saldos (R4 · Transversal) | 2×3=6 | Alto | Mitigar: ensayos, conciliación por cuenta, cutover por etapas con rollback | Cero diferencias en el ensayo final | 004 · PO y Tech lead · Alto | 3 |
| R-10 | Fuga de datos entre tenants (D4 · Clientes y Tenants) | 2×3=6 | Alto | Mitigar: RLS y revisión de accesos | Lectura cruzada que debe fallar | 007 · Líder de seguridad · Medio | 3 |
| R-11 | CyberSource, Shufti o Twilio caídos o lentos (D1 · Integraciones) | 2×2=4 | Medio | Mitigar: Circuit Breaker, Retry, timeouts, degradación | Simular la caída de cada proveedor | 001, 003 · Tech lead · Bajo | 2 |
| R-12 | El regulador no acepta la región de Azure (R1a · Transversal) | 2×3=6 | Alto | Evitar: confirmar la región antes de construir | Aprobación escrita | 008 · Product Owner · Bajo | 3 |
| R-13 | Un operador de back-office abusa de sus permisos (D3 · Back-office) | 1×3=3 | Medio | Mitigar: RBAC, doble aprobación, auditoría | Revisión mensual de acciones | 006 · Líder de seguridad · Bajo | 2 |
| R-14 | El equipo no domina outbox, idempotencia, mensajería y Container Apps (Transversal) | 2×2=4 | Medio | Mitigar: *spikes*, trabajo en pareja, capacitación | *Game day* trimestral | 001, 003 · Tech lead · Medio | 2 |
| R-15 | Costo de Azure excesivo para una base en descenso (Transversal) | 2×2=4 | Medio | Mitigar: modelo de costos; empezar en el nivel mínimo que cumple | Revisión mensual costo/uso | 002, 003, 008 · Arquitecto y dirección · Bajo | 2 |

## 7.3 Evaluación de riesgos por criterio y componente
Cuando hay varios riesgos en una celda se toma el mayor; «—» indica que no se identificó riesgo en esta pasada.

| Criterio | Gateway | Identidad | Clientes y Tenants | Transacciones y Ledger | Notificaciones | Bus | Integraciones | Transversal | Total |
|---|---|---|---|---|---|---|---|---|---|
| Disponibilidad | — | 4 | — | 6 | — | 4 | 4 | — | **18** |
| Desempeño | — | — | — | 4 | — | — | — | — | **4** |
| Seguridad | — | 6 | 3 | 4 | — | — | — | 6 | **19** |
| Configurabilidad | — | — | 6 | — | — | — | — | — | **6** |
| Observabilidad | — | — | — | — | — | — | — | 6 | **6** |
| Factibilidad | — | — | — | — | — | — | — | 6 | **6** |
| **Total** | **0** | **10** | **9** | **14** | **0** | **4** | **4** | **18** | **59** |

**Filtrada (solo altos):**

| Criterio | Identidad | Clientes y Tenants | Transacciones y Ledger | Transversal | Total |
|---|---|---|---|---|---|
| Disponibilidad | — | — | 6 | — | **6** |
| Seguridad | 6 | — | — | 6 | **12** |
| Configurabilidad | — | 6 | — | — | **6** |
| Observabilidad | — | — | — | 6 | **6** |
| Factibilidad | — | — | — | 6 | **6** |
| **Total** | **6** | **6** | **6** | **18** | **36** |

**Lectura.** Los altos se concentran en lo transversal (medición, migración, región). Transacciones y Ledger es el componente con más riesgo. Gateway y Notificaciones sin riesgos registrados deben revisarse.

**Temas de riesgo:** (1) sin medición no hay garantía: R-08, R-04; (2) dinero y migración: R-07, R-09; (3) regulación y datos: R-10, R-12; (4) recuperación ante desastre: R-01.

**Registro vivo.** Se versiona junto al código y se revisa en cada incremento y ante incidentes, cambios de tenant o proveedor, la primera medición real o cambios de estado de un ADR. Próximos pasos: lluvia de riesgos colectiva sobre los diagramas C4, umbrales de probabilidad observables y dueños reales.

---

# 8. Evaluación de arquitectura

## 8.1 Presentación
[`presentacion/index.html`](presentacion/index.html): 20 minutos.

| Bloque | Min | Presenta |
|---|---|---|
| Contexto del problema: requerimientos y usuarios | 3 | Daniel |
| Drivers: metas, atributos, escenarios, restricciones y preocupaciones | 4 | Daniel |
| Diseño: estilo y C4 hasta componentes | 7 | Andrés |
| Decisiones de arquitectura (ADR) | 3 | Andrés |
| Análisis de riesgos y cierre | 3 | Daniel |

## 8.2 Árbol de utilidad
E1 · falla de la BD del ledger **(H, H)** · E2 · contención en el pico **(H, M)** · E3 · toma de cuenta **(H, M)**.

## 8.3 Riesgos y no-riesgos
- **Riesgos:** R-01 a R-15 (sección 7).
- **No-riesgos, con su supuesto:** base por servicio y ACID local (el pago no cruza servicios); notificaciones fuera de la transacción (un retraso de segundos es aceptable); validación local de JWT y *step-up token* (las llaves se rotan y distribuyen bien).

## 8.4 Puntos de sensibilidad
- Réplicas y zonas → disponibilidad y costo.
- Tamaño de lotes y concurrencia del Worker → latencia de pagos.
- Umbrales de reglas de riesgo y límites (100 RPM, 5 intentos) → fraude, fricción y rechazo de legítimos.
- Vida del token (15 min) → seguridad y fricción.
- SLA de 99,95% → redundancia y costo.

## 8.5 Puntos de trade-off
| Decisión | Mejora | Empeora |
|---|---|---|
| Business Critical zona redundante (ADR-002) | Disponibilidad y RPO = 0 | Costo |
| Bus y outbox (ADR-003) | Disponibilidad y desempeño del pago | Consistencia inmediata y complejidad |
| Step-up (ADR-006) | Seguridad | Experiencia del usuario |
| Base compartida con RLS (ADR-007) | Costo y velocidad de alta | Aislamiento fuerte |
| Servicios gruesos (ADR-001) | Simplicidad y costo | Escalado independiente |

---

# Anexo. Evolución del trabajo

El documento se construyó de forma iterativa. Estos son los cambios de rumbo que explican el resultado.

| Iteración | Qué cambió | Por qué |
|---|---|---|
| Contexto y atributos | La sección 1 se organizó desde el negocio (problema, objetivos, stakeholders, restricciones) | Que cada atributo se pueda trazar a un objetivo |
| Escala real | Se retiraron cifras sin respaldo medido y E2 se ajustó a ~900 usuarios | El problema es la contención, no el volumen |
| Complejidad proporcional | De una propuesta inicial con Redis, CQRS, Kafka, Saga, Cosmos DB y almacén analítico se pasó a lo que exige un escenario | Evitar el sobrediseño |
| Síntoma diario | Se separó la degradación diaria de las caídas y los picos; se añadió la conectividad variable (R6) y el reintento seguro en ADR-004 | El usuario no sabía si su operación se había cobrado |
| Estilo | ADR-001 se amplió con criterios derivados de los drivers, cuantos y nueve estilos comparados | Es la decisión que condiciona las demás |
| Enfoque | Se fijó el SLA de 99,95%; la consistencia salió del top 5 y entró la observabilidad | Priorizar disponibilidad (CAP) y poder verificarla |
| Alcance de escenarios y vistas | Se dejaron tres escenarios (E1–E3) y el modelo C4 hasta componentes | Ajustarse a lo pedido y profundizar en ello |
| Verificación | Se revisaron tácticas, patrones, campos de ADR, matriz de riesgos y diagramas | Consistencia interna del documento |
