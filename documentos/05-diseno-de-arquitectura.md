# 5. Diseño de arquitectura

> Proyecto WallPay · [Índice](README.md)
>
> Diseño con **ADD (Attribute-Driven Design)**. Los diagramas C4 se definen en DSL de Structurizr (`../diagramas/workspace.dsl`) y se renderizan a PNG (`../diagramas/png/`). Los servicios de Azure son una propuesta del equipo.

_Estado: borrador._

## 5.1 Propósito del diseño y alcance
- **Propósito:** definir la arquitectura **TO-BE recomendada** de WallPay para operar en Curazao con disponibilidad y desempeño estables en los picos, cumpliendo el SLA de 99,95%, y listo para sumar islas sin cambiar código.
- **Tipo de diseño:** *brownfield*. Parte de la plataforma actual (Laravel on-premise) y de la reescritura en curso (.NET 10, tres servicios, Azure). El diseño conserva lo que sirve de esa reescritura (los tres servicios de dominio, SQL Server, React Router 8) y cambia lo que impide cumplir los escenarios: la comunicación síncrona entre servicios, el trabajo diferido sobre la misma base que los pagos y las notificaciones dentro de la transacción.
- **Contexto del sistema:** nivel 1 de C4 (sección 5.6).
- **Alcance:** una isla (Curazao) hoy; el diseño no debe cambiar para sumar más.

## 5.2 Drivers de arquitectura (máximo 5)
Cada driver es un requisito arquitectónicamente significativo: se traza hasta un objetivo de negocio (sección 1), un atributo (sección 2) y una medida verificable.

| ID | Driver | Objetivo | Escenario | Medida clave |
|---|---|---|---|---|
| D1 | **Disponibilidad** ante la falla de la BD del ledger | OB1 | E1 | SLA ≥ 99,95% mensual · detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 · 0 cobros duplicados |
| D2 | **Desempeño** bajo contención en la carga pico | OB2 | E2 | p95 ≤ 1,5 s · p99 ≤ 3 s · 0 solicitudes perdidas · trabajo diferido en ≤ 15 min |
| D3 | **Seguridad**: toma de cuenta con ataques automatizados | OB4 | E3 | Detección < 2 s · ≤ 100 RPM por IP y ≤ 5 intentos fallidos por cuenta/min · 0 fondos sin verificar |
| D4 | **Configurabilidad multi-tenant**: alta de una isla sin cambiar código | OB3 | — | 0 cambios de código y 0 despliegues; isla operando en ≤ 1 día laboral; configuración propagada en ≤ 60 s |
| D5 | **Observabilidad**: saber si se cumple el SLA y los escenarios | OB1, OB2 | — | 100% de las solicitudes con id de correlación · disponibilidad, p95/p99 y errores medidos · alerta en ≤ 1 min · línea base antes del cutover |

D1 a D3 tienen escenario en la sección 3. D4 y D5 completan el top 5 y se verifican con la medida de la tabla.

**Funcionalidad primaria** (la que condiciona la estructura): RF3 ledger y billetera, RF4 recargas, RF6 pagos (P2P, QR, programados), RF2 KYC, RF12 multi-tenant, RF13 integraciones.

**Restricciones:** R1 Azure y R1a región aceptada por el regulador · R2 .NET 10, SQL Server y React Router 8 · R3 CyberSource, Shufti y Twilio · R4 migración desde el legacy con cutover controlado · R5 idiomas paulatinos y moneda por tenant · R6 conectividad variable · R7 SLA de 99,95%.

**Preocupaciones arquitectónicas:**
- **Medir:** la empresa no instrumenta la plataforma, así que ninguna medida se puede verificar hoy.
- **Complejidad proporcional:** ~900 usuarios y cero tolerancia a sobrediseñar. Cada elemento debe responder a un escenario.
- **Capacidad del equipo** para operar patrones nuevos (outbox, idempotencia, mensajería).
- **Costo de Azure** frente a una base de usuarios que está en descenso.

## 5.3 Estilo arquitectónico
**Arquitectura basada en servicios** (*service-based*): pocos servicios de dominio, de grano grueso, detrás de un API Gateway, más **mensajería asíncrona de tipo broker** solo para integrar y notificar. Lo habitual en este estilo es una base compartida; aquí se usa la variante de **una base por dominio**, para que una base no sea el punto de falla ni de contención de todos. La elección compara nueve estilos (capas, monolito modular, microkernel, tuberías y filtros, basada en servicios, SOA, microservicios, basada en eventos y basada en espacio) contra cinco criterios derivados de los drivers; el análisis completo y los motivos de cada descarte están en el **ADR-001**. Aquí se resume la comparación con las tres alternativas más cercanas.

| Se evalúa | Monolito modular | **Basada en servicios (elegido)** | Microservicios |
|---|---|---|---|
| Aislar la caída de Notificaciones, jobs e Identidad de los pagos (D1, D2) | ✗ un solo proceso | ✓ | ✓ |
| Transacción local del pago en el ledger (RF3) | ✓ | ✓ dentro del servicio | ✗ exige sagas |
| Costo y complejidad operativa con ~900 usuarios | el menor | moderado | ✗ el mayor |
| Coherencia con la reescritura en curso (3 servicios) | ✗ rehace el rumbo | ✓ | ✗ la parte más fina |

## 5.4 Iteraciones ADD
Cada iteración sigue los pasos de ADD: objetivo, elementos que se refinan, conceptos de diseño, instanciación (elementos, responsabilidades e interfaces), bocetos y decisiones, y análisis.

### Iteración 0 · Estructura general (todos los drivers, restricciones R1–R3)
- **Objetivo:** definir la estructura general: cuántas unidades desplegables hay, qué datos tiene cada una y cómo se comunican.
- **Elemento refinado:** el sistema completo.
- **Conceptos:** estilo basado en servicios; **API Gateway** (patrón); **base de datos por servicio**; mensajería broker; componentes externos gestionados de Azure (Container Apps, SQL Database, Service Bus).
- **Instanciación:** Identidad, Clientes y Tenants, Transacciones (con su Worker) y Notificaciones; un Gateway; un bus. Las alcancías pasan al servicio de Transacciones porque son subcuentas del ledger.
- **Interfaces:** API JSON/HTTPS desde la app y el portal hacia el Gateway y de este a los servicios; SQL de cada servicio a su base; eventos por AMQP a través del bus. Los proveedores externos se integran por HTTPS (llamadas salientes y webhooks).
- **Decisiones:** ADR-001 (estilo) y ADR-008 (cómputo).
- **Análisis:** queda la estructura. Cada driver se refina en una iteración propia.

### Iteración 1 · D1 Disponibilidad (E1)
- **Objetivo:** detectar la falla del nodo primario del ledger en ≤ 10 s y recuperarse en ≤ 60 s con RPO = 0.
- **Elementos refinados:** BD del Ledger, contenedores de cómputo y la recepción de solicitudes y webhooks.
- **Tácticas:**
  - *Detect Faults:* **Monitor**, **Heartbeat** (señal periódica de salud que emiten la base y las réplicas).
  - *Recover from Faults:* **Redundant Spare** (réplica síncrona con failover automático), **Retry**, **Graceful Degradation** (si CyberSource falla, solo se degradan las recargas con tarjeta).
  - *Prevent Faults:* **Removal from Service** (el nodo dañado sale del balanceo) y **Transactions** (asiento y outbox atómicos).
- **Patrones:** Redundant Spare en caliente; Circuit Breaker y Retry con backoff hacia los proveedores; Transactional Outbox e Inbox; Idempotency Key.
- **Instanciación:** BD del Ledger en Azure SQL *Business Critical* zona redundante; al menos dos réplicas de cada servicio en zonas distintas; región secundaria asíncrona para DR. *Idempotency Filter*, *Webhook Inbox Handler* y *Ledger Module* en el servicio de Transacciones, para que reintentar sea seguro (RF3).
- **Interfaces:** señal de salud de cada réplica hacia la plataforma; conexión SQL de la API y del Worker a la BD del Ledger con reintento ante el failover; cabecera Idempotency-Key en las operaciones que mueven dinero; HTTPS hacia los proveedores con timeout y Circuit Breaker.
- **Decisiones:** ADR-002, ADR-003, ADR-004 y ADR-008.
- **Análisis:** E1 se cubre ante la falla de un nodo o una zona. La caída de una **región** queda con RPO > 0 y puede romper el SLA del mes (riesgo en la sección 7).

### Iteración 2 · D2 Desempeño (E2)
- **Objetivo:** cumplir p95 ≤ 1,5 s y p99 ≤ 3 s en la carga pico, con el batch activo.
- **Elementos refinados:** API Gateway, Servicio de Transacciones (API y Worker), BD del Ledger y Servicio de Notificaciones.
- **Causa a atacar:** la contención, no el volumen. El batch de recurrentes y las notificaciones compiten con los pagos por la misma base y la misma cadena síncrona.
- **Tácticas:**
  - *Control Resource Demand:* **Manage Work Requests** (rate limiting del Gateway), **Limit Event Response** y **Prioritize Events** (pagos en tiempo real antes que lo diferible).
  - *Manage Resources:* **Maintain Multiple Copies of Computations** (réplicas del servicio), **Maintain Multiple Copies of Data** (réplica legible y caché de configuración), **Schedule Resources** (lotes pequeños, concurrencia limitada) y **Bound Queue Sizes**.
- **Patrones:** Throttling, Load Balancer y Competing Consumers.
- **Instanciación:** el trabajo diferido sale de la API a un **Worker** que corre a baja prioridad; las notificaciones salen de la transacción y se consumen del bus; los reportes leen de la réplica; el Servicio de Transacciones no llama a otros servicios en el pago.
- **Interfaces:** el Worker toma el trabajo vencido y el outbox de la BD del Ledger por SQL y publica en el bus; Notificaciones consume del bus; los reportes consultan la réplica legible en modo de solo lectura.
- **Decisiones:** ADR-003 y ADR-005.
- **Análisis:** E2 es alcanzable porque se elimina la causa. Hay que **medirlo** (D5), porque no hay línea base.

### Iteración 3 · D3 Seguridad (E3)
- **Objetivo:** detectar el ataque en < 2 s e impedir que salga dinero sin verificación, sin afectar a los usuarios legítimos.
- **Elementos refinados:** API Gateway, Servicio de Identidad y Servicio de Transacciones.
- **Tácticas:**
  - *Detect Attacks:* **Detect Intrusion** y **Detect Service Denial**.
  - *Resist Attacks:* **Identify Actors** (device binding), **Authenticate Actors** (step-up con un segundo factor que no es SMS) y **Limit Access** (solo el Gateway es público, 100 RPM por IP).
  - *React to Attacks:* **Restrict Login**, **Revoke Access** e **Inform Actors**.
  - *Recover from Attacks:* **Audit** (registro append-only) y **Nonrepudiation**.
- **Patrones:** Security Gateway; step-up authentication con device binding.
- **Instanciación:** límite por IP en el Gateway; *Account Protection* (límite por cuenta), *Step-up Challenge Service* y *Device Registry* en Identidad; *Risk & Limits Evaluator* en Transacciones, que decide con datos locales y **no llama a Identidad en el camino del pago**. La evaluación se dimensiona para al menos 35 solicitudes simultáneas (ley de Little, E3).
- **Interfaces:** API de reto y verificación de step-up en Identidad (JSON/HTTPS); el *step-up token* firmado viaja en la solicitud de pago; los avisos al titular salen como eventos hacia Notificaciones.
- **Decisión:** ADR-006.
- **Análisis:** se cubre E3. Quedan el ataque distribuido en muchas IP y el dispositivo robado y desbloqueado.

### Iteración 4 · D4 Configurabilidad multi-tenant
- **Objetivo:** que una isla nueva se dé de alta solo con datos y que su configuración llegue a los servicios en ≤ 60 s.
- **Elementos refinados:** Servicio de Clientes y Tenants, y los consumidores de configuración (Transacciones y Notificaciones).
- **Conceptos:** configuración externalizada y versionada por tenant, propagada por eventos; *feature flags*; catálogos de idioma y plantillas por tenant. Aislamiento de datos en **base compartida con `tenant_id`** y refuerzo en la base (seguridad a nivel de fila).
- **Instanciación:** *Tenant Configuration Module* en Clientes (fuente de verdad) y *Tenant Config Cache* en Transacciones y Notificaciones, actualizados por el evento de cambio.
- **Interfaces:** API de back-office para configurar tenants (JSON/HTTPS); evento de cambio de configuración, con tenant y versión, publicado por outbox en el bus.
- **Decisión:** ADR-007.
- **Análisis:** una isla nueva es un **alta de datos**. El riesgo es la fuga entre tenants por un filtro mal puesto (sección 7).

### Iteración 5 · D5 Observabilidad
- **Objetivo:** poder medir el SLA y las medidas de E1 a E3, con alerta en ≤ 1 min.
- **Elementos refinados:** todos los contenedores.
- **Conceptos:** instrumentación común de trazas, métricas y logs con un id de correlación.
- **Instanciación:** todos los contenedores emiten telemetría con OpenTelemetry hacia Azure Monitor / Application Insights; paneles y alertas para el SLA y las medidas de E1 a E3.
- **Interfaces:** exportación de telemetría por OTLP; un id de correlación viaja en cada solicitud HTTP y en cada evento.
- **Decisión:** ADR-009.
- **Análisis:** es la condición para verificar los demás drivers. Falta la línea base.

## 5.5 Conceptos de diseño
| Tipo | Concepto | Driver |
|---|---|---|
| Estilo | Basada en servicios, con broker de mensajes para integrar | Todos |
| Patrón | API Gateway (Security Gateway y Throttling) · Load Balancer · Redundant Spare · Circuit Breaker · Base de datos por servicio · Transactional Outbox e Inbox · Idempotency Key · Competing Consumers | D1, D2, D3 |
| Patrón | Step-up authentication y device binding · Anti-corruption layer hacia cada proveedor · Ledger de doble entrada append-only (RF3) | D3, D1 |
| Táctica de disponibilidad | Monitor, Heartbeat, Redundant Spare, Retry, Graceful Degradation, Removal from Service, Transactions | D1 |
| Táctica de desempeño | Manage Work Requests, Limit Event Response, Prioritize Events, Maintain Multiple Copies of Computations, Maintain Multiple Copies of Data, Schedule Resources, Bound Queue Sizes | D2 |
| Táctica de seguridad | Detect Intrusion, Detect Service Denial, Identify Actors, Authenticate Actors, Limit Access, Restrict Login, Revoke Access, Inform Actors, Audit, Nonrepudiation | D3 |
| Componente externo | Azure Container Apps · Azure SQL Database (Business Critical, zona redundante) · Azure Service Bus · Azure Key Vault · Azure Monitor / Application Insights | D1–D5 |

> Los servicios de Azure, el estilo basado en servicios y la seguridad a nivel de fila no son tácticas del árbol: son la instanciación elegida.

### Conceptos considerados y descartados
Se descartan para no sobrediseñar: ningún elemento se justifica por volumen, solo por un escenario.

| Concepto | Por qué no |
|---|---|
| Redis (caché, idempotency keys, rate limit) | Con ~900 usuarios, las idempotency keys y los límites caben en SQL y en el Gateway. Sin escenario que lo motive |
| CQRS con persistencia políglota y proyecciones | La contención se resuelve separando el trabajo diferido y la réplica legible; CQRS suma consistencia eventual en el saldo |
| Event Sourcing del ledger | El ledger append-only da la trazabilidad sin reconstruir el estado desde eventos |
| Cosmos DB y almacén analítico (Fabric) | Sin escenario; la réplica legible cubre los reportes |
| Kafka o RabbitMQ autoadministrados | Operar un broker cuesta más que el volumen que se mueve; se prefiere uno gestionado |
| Saga entre servicios | Los pagos son ACID dentro de un servicio; necesitar una saga indicaría una frontera mal trazada |
| Microservicios finos (Ledger y Payments separados) | Rompe la transacción local del pago y sube el costo operativo |
| Base de datos por tenant | Costo sin beneficio con una sola isla; se reevalúa para tenants grandes |

## 5.6 Arquitectura refinada (modelo C4)
Fuente: [`../diagramas/workspace.dsl`](../diagramas/workspace.dsl). Los PNG están en [`../diagramas/png/`](../diagramas/png/).

### Nivel 1 · Contexto
![Contexto](../diagramas/png/01-contexto.png)

WallPay lo usan personas, negocios, agentes y operadores de back-office. Depende de CyberSource (pagos con tarjeta), Shufti (KYC), Twilio (SMS/OTP) y de proveedores de email y push.

### Nivel 2 · Contenedores
![Contenedores](../diagramas/png/02-contenedores.png)

| Contenedor | Responsabilidad | Driver |
|---|---|---|
| App móvil y Portal de administración | Interfaces de usuario y de back-office | — |
| API Gateway | Entrada única, rate limiting, validación local de JWT, webhooks | D1, D2, D3 |
| Servicio de Identidad + BD | Autenticación, dispositivos, tokens, step-up, auditoría de acceso | D3 |
| Servicio de Clientes y Tenants + BD | Onboarding, KYC, contactos, configuración por tenant, back-office | D4 |
| Servicio de Transacciones (API) + BD del Ledger | Ruta crítica de pagos y ledger | D1, D2, D3 |
| Worker de Transacciones | Recurrentes, conciliación, reportes y relay del outbox | D2 |
| Servicio de Notificaciones + BD | Push, email y SMS fuera de la transacción | D1, D2 |
| Bus de mensajes | Integración asíncrona con outbox e inbox | D1, D2 |

### Nivel 3 · Componentes
| Servicio | Diagrama |
|---|---|
| Transacciones (API) | ![Transacciones](../diagramas/png/03-componentes-transacciones.png) |
| Worker de Transacciones | ![Worker](../diagramas/png/04-componentes-worker.png) |
| Identidad | ![Identidad](../diagramas/png/05-componentes-identidad.png) |
| Clientes y Tenants | ![Clientes](../diagramas/png/06-componentes-clientes.png) |
| Notificaciones | ![Notificaciones](../diagramas/png/07-componentes-notificaciones.png) |

## 5.7 Trazabilidad del diseño
| Driver | Elementos que lo cumplen | ADR | Riesgos |
|---|---|---|---|
| D1 Disponibilidad | BD del Ledger zona redundante, ≥ 2 réplicas en zonas distintas, Circuit Breaker, Idempotency Filter, Webhook Inbox, Outbox, región DR | 002, 003, 004, 008 | R-01, R-02, R-03, R-07, R-11 |
| D2 Desempeño | Worker separado, bus, réplica legible, caché de configuración, rate limiting | 003, 005 | R-04, R-08 |
| D3 Seguridad | Gateway con límites, Account Protection, Step-up, Device Registry, auditoría append-only | 006 | R-05, R-06, R-13 |
| D4 Configurabilidad | Tenant Configuration Module, caché por evento, RLS | 007 | R-10 |
| D5 Observabilidad | OpenTelemetry en todos los contenedores, paneles y alertas | 009 | R-08 |

## 5.8 Análisis del diseño (paso 7 de ADD)
- **Cubierto:** E1 ante falla de nodo o zona; E2 por eliminación de la contención; E3 con límites, detección y step-up; D4 y D5 por diseño.
- **Abierto, pasa a la sección 7:** DR entre regiones, región aceptada por el regulador, tier del bus, medición, migración de saldos del legacy y capacidad del equipo.
- **Pendiente:** validar el diseño con una revisión de otra persona (risk storming sobre estos diagramas) y con un ejercicio de failover y una prueba de carga que verifiquen E1 y E2.
