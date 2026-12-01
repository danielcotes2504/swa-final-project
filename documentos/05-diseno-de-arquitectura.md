# 5. Diseño de arquitectura

> Proyecto WallPay · [Índice](README.md)
>
> Diseño con **ADD (Attribute-Driven Design)**. Los diagramas C4 se definen en DSL de Structurizr (`../diagramas/workspace.dsl`) y se renderizan a PNG (`../diagramas/png/`). Los servicios de Azure son una propuesta del equipo.

_Estado: borrador._

## 5.1 Propósito del diseño y alcance
- **Propósito:** definir la arquitectura **TO-BE recomendada** de WallPay para operar en Curazao con disponibilidad y desempeño estables en los picos, sin dobles cobros, y listo para sumar islas sin cambiar código.
- **Tipo de diseño:** *brownfield*. Parte de la plataforma actual (Laravel on-premise) y de la reescritura en curso (.NET 10, tres servicios, Azure)/. El diseño conserva lo que sirve de esa reescritura (los tres servicios de dominio, SQL Server, React Router 8) y cambia lo que impide cumplir los escenarios: la comunicación síncrona entre servicios, el trabajo diferido sobre la misma base que los pagos y las notificaciones dentro de la transacción.
- **Contexto del sistema:** nivel 1 de C4 (sección 5.6).
- **Alcance:** una isla (Curazao) hoy; el diseño no debe cambiar para sumar más.

## 5.2 Drivers de arquitectura (máximo 5)
Cada driver es un requisito arquitectónicamente significativo: se traza hasta un objetivo de negocio (sección 1), un atributo (sección 2) y una medida verificable.

| ID | Driver | Objetivo | Escenario | Medida clave |
|---|---|---|---|---|
| D1 | **Disponibilidad** ante la falla de la BD del ledger | OB1 | E1 | Detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 · 0 cobros duplicados |
| D2 | **Desempeño** bajo contención en la carga pico | OB2 | E2 | p95 ≤ 1,5 s · p99 ≤ 3 s · 0 solicitudes perdidas · trabajo diferido en ≤ 15 min |
| D3 | **Seguridad**: toma de cuenta con credenciales robadas | OB4 | E3 | 100% de transferencias desde dispositivos nuevos con verificación · 0 fondos sin verificar · detección < 2 s |
| D4 | **Consistencia**: webhook duplicado sin doble cobro | OB5 | E4 (abajo) | 0 efectos duplicados ante N entregas del mismo webhook |
| D5 | **Configurabilidad multi-tenant**: alta de una isla sin cambiar código | OB3 | E5 (abajo) | 0 cambios de código y 0 despliegues de servicios para una isla nueva |

Los escenarios E4 y E5 completan los dos drivers del top 5 que no tenían escenario en la sección 3. Se resumen aquí con las seis partes y deben pasar a esa sección.

| Parte | E4 · Consistencia | E5 · Configurabilidad |
|---|---|---|
| Fuente | CyberSource (externa), por reintento del proveedor o de la red | Operador de back-office de Leeward Fintech Group |
| Estímulo | Entrega del mismo webhook de pago dos o más veces, o fuera de orden | Alta de una isla nueva con su moneda, tarifas, límites, plantillas e idioma |
| Artefacto | Servicio de Transacciones: recepción de webhooks y ledger | Servicio de Clientes y Tenants y consumidores de configuración |
| Ambiente | Operación normal y carga pico | Operación normal, sin ventana de mantenimiento |
| Respuesta | Aplica el efecto una sola vez, ignora los duplicados y registra el evento | Registra el tenant y propaga su configuración a los servicios |
| Medida | 0 saldos descuadrados y 0 dobles cobros en 100% de las entregas duplicadas | El tenant opera en ≤ 1 día laboral sin tocar código ni desplegar servicios; la configuración llega a los servicios en ≤ 60 s |

**Funcionalidad primaria** (la que condiciona la estructura): RF3 ledger y billetera, RF4 recargas, RF6 pagos (P2P, QR, programados), RF2 KYC, RF12 multi-tenant, RF13 integraciones.

**Restricciones:** R1 Azure y R1a región aceptada por el regulador · R2 .NET 10, SQL Server y React Router 8 · R3 CyberSource, Shufti y Twilio · R4 migración desde el legacy con cutover controlado · R5 idiomas paulatinos y moneda por tenant.

**Preocupaciones arquitectónicas:**
- **Medir:** la empresa no instrumenta la plataforma, así que ninguna medida se puede verificar hoy.
- **Complejidad proporcional:** ~900 usuarios y cero tolerancia a sobrediseñar. Cada elemento debe responder a un escenario.
- **Capacidad del equipo** para operar patrones nuevos (outbox, idempotencia, mensajería).
- **Costo de Azure** frente a una base de usuarios que está en descenso.

## 5.3 Estilo arquitectónico
**Arquitectura basada en servicios** (*service-based*): pocos servicios de dominio, de grano grueso, con su propia base, detrás de un API Gateway, más **mensajería asíncrona de tipo broker** solo para integrar y notificar. La elección compara los ocho estilos (capas, monolito modular, microkernel, tuberías y filtros, basada en servicios, SOA, microservicios y basada en eventos) contra cinco criterios derivados de los drivers; el análisis completo y los motivos de cada descarte están en el **ADR-001**. Aquí se resume la comparación con las tres alternativas más cercanas.

| Se evalúa | Monolito modular | **Basada en servicios (elegido)** | Microservicios |
|---|---|---|---|
| Aislar la caída de Notificaciones, jobs e Identidad de los pagos (D1, D2) | ✗ un solo proceso | | |
| Transacciones ACID locales en el ledger (D4) | | dentro del servicio | ✗ exige sagas |
| Costo y complejidad operativa con ~900 usuarios | el menor | moderado | ✗ el mayor |
| Coherencia con la reescritura en curso (3 servicios) | ✗ rehace el rumbo | | ✗ la parte más fina |

## 5.4 Iteraciones ADD
Cada iteración sigue los pasos de ADD: objetivo, elementos que se refinan, conceptos de diseño, instanciación (elementos, responsabilidades e interfaces), bocetos y decisiones, y análisis.

### Iteración 0 · Estructura general (todos los drivers, restricciones R1–R3)
- **Elemento refinado:** el sistema completo.
- **Conceptos:** estilo basado en servicios; **API Gateway** (patrón); **base de datos por servicio**; mensajería broker; componentes externos gestionados de Azure (Container Apps, SQL Database, Service Bus).
- **Instanciación:** Identidad, Clientes y Tenants, Transacciones (con su Worker) y Notificaciones; un Gateway; un bus. Las alcancías pasan al servicio de Transacciones porque son subcuentas del ledger.
- **Decisiones:** ADR-001 (estilo) y ADR-008 (cómputo).
- **Análisis:** queda la estructura. Cada driver se refina en una iteración propia.

### Iteración 1 · D1 Disponibilidad (E1)
- **Elementos refinados:** BD del Ledger y los contenedores de cómputo.
- **Tácticas (árbol de disponibilidad):**
  - *Detect Faults:* **Monitor**, **Heartbeat** (health checks del cómputo y de la base).
  - *Recover from Faults:* **Redundant Spare** (réplica síncrona con failover automático), **Retry**, **Graceful Degradation** (si CyberSource falla, solo se degradan las recargas con tarjeta).
  - *Prevent Faults:* **Removal from Service** (el nodo dañado sale del balanceo) y **Transactions** (asiento y outbox atómicos).
- **Patrones:** Circuit Breaker y Retry con backoff hacia los proveedores; Outbox.
- **Instanciación:** BD del Ledger en Azure SQL *Business Critical* zona redundante; al menos dos réplicas de cada servicio en zonas distintas; región secundaria asíncrona para DR.
- **Decisiones:** ADR-002 y ADR-008.
- **Análisis:** E1 se cubre ante la falla de un nodo o una zona. La caída de una **región** queda con RPO > 0 (riesgo en la sección 7).

### Iteración 2 · D2 Desempeño (E2)
- **Causa a atacar:** la contención, no el volumen. El batch de recurrentes y las notificaciones compiten con los pagos por la misma base y la misma cadena síncrona.
- **Tácticas (árbol de desempeño):**
  - *Control Resource Demand:* **Manage Work Requests** y **Limit Event Response** (rate limiting del Gateway), **Prioritize Events** (pagos en tiempo real antes que lo diferible).
  - *Manage Resources:* **Bound Queue Sizes**, **Schedule Resources** (lotes pequeños, concurrencia limitada), **Maintain Multiple Copies of Data** (réplica legible para reportes) y **Introduce Concurrency** (varias réplicas del servicio).
- **Instanciación:** el trabajo diferido sale de la API a un **Worker** que corre a baja prioridad; las notificaciones salen de la transacción y se consumen del bus; los reportes leen de la réplica; el Servicio de Transacciones no llama a otros servicios en el pago (la configuración del tenant está en una caché local).
- **Decisiones:** ADR-003 y ADR-005.
- **Análisis:** E2 es alcanzable porque se elimina la causa. Hay que **medirlo** (ADR-009), porque no hay línea base.

### Iteración 3 · D4 Consistencia (E4)
- **Tácticas:** **Transactions** y **Exception Prevention** (idempotencia: el duplicado no llega a producir efecto).
- **Patrones:** **Idempotency Key** en la API; **Inbox** con deduplicación por id de evento en cada webhook; **ledger de doble entrada append-only**; **Transactional Outbox**; consumidores idempotentes.
- **Instanciación:** *Idempotency Filter*, *Webhook Inbox Handler* y *Ledger Module* en el servicio de Transacciones. El mismo Inbox se usa para los callbacks de Shufti.
- **Decisión:** ADR-004.
- **Análisis:** se cubre el duplicado y el reintento. El webhook **fuera de orden** requiere una máquina de estados del pago, que se detalla en el diseño del componente.

### Iteración 4 · D3 Seguridad (E3)
- **Tácticas (árbol de seguridad):**
  - *Resist Attacks:* **Authenticate Actors** (step-up con un segundo factor que no es SMS), **Identify Actors** (device binding), **Limit Access**, **Limit Exposure** (JWT de 15 min con refresh rotable), **Encrypt Data**, **Validate Input**.
  - *React to Attacks:* **Restrict Login**, **Revoke Access** e **Inform Actors** (notifica al titular).
  - *Recover from Attacks:* **Audit** (registro append-only) y **Nonrepudiation**.
- **Instanciación:** *Step-up Challenge Service* y *Device Registry* en Identidad; *Risk & Limits Evaluator* en Transacciones, que decide con datos locales y **no llama a Identidad en el camino del pago**: Identidad emite un *step-up token* firmado y ligado a la operación, y Transacciones lo valida sin red.
- **Decisión:** ADR-006.
- **Análisis:** se cubre E3. Queda el riesgo de un dispositivo robado y desbloqueado.

### Iteración 5 · D5 Configurabilidad multi-tenant (E5)
- **Conceptos:** configuración externalizada y versionada por tenant, propagada por eventos; *feature flags*; catálogos de idioma y plantillas por tenant. Aislamiento de datos en **base compartida con `tenant_id`** y refuerzo en la base (seguridad a nivel de fila).
- **Instanciación:** *Tenant Configuration Module* en Clientes (fuente de verdad) y *Tenant Config Cache* en Transacciones y Notificaciones, actualizados por el evento de cambio.
- **Decisión:** ADR-007.
- **Análisis:** una isla nueva es un **alta de datos**. El riesgo es la fuga entre tenants por un filtro mal puesto (sección 7).

## 5.5 Conceptos de diseño
| Tipo | Concepto | Driver |
|---|---|---|
| Estilo | Basada en servicios, con broker de mensajes para integrar | Todos |
| Patrón | API Gateway · Base de datos por servicio · Transactional Outbox e Inbox · Idempotency Key · Circuit Breaker y Retry con backoff · Anti-corruption layer hacia cada proveedor · Competing Consumers en notificaciones | D1, D2, D4 |
| Patrón | Ledger de doble entrada append-only · Step-up authentication y device binding | D4, D3 |
| Táctica de disponibilidad | Monitor, Heartbeat, Redundant Spare, Retry, Graceful Degradation, Removal from Service, Transactions | D1 |
| Táctica de desempeño | Manage Work Requests, Limit Event Response, Prioritize Events, Bound Queue Sizes, Schedule Resources, Maintain Multiple Copies of Data, Introduce Concurrency | D2 |
| Táctica de seguridad | Authenticate Actors, Identify Actors, Limit Access, Limit Exposure, Encrypt Data, Validate Input, Restrict Login, Revoke Access, Inform Actors, Audit | D3 |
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
| API Gateway | Entrada única, rate limiting, validación local de JWT, webhooks | D2, D3 |
| Servicio de Identidad + BD | Autenticación, dispositivos, tokens, step-up, auditoría de acceso | D3 |
| Servicio de Clientes y Tenants + BD | Onboarding, KYC, contactos, configuración por tenant, back-office | D5 |
| Servicio de Transacciones (API) + BD del Ledger | Ruta crítica de pagos y ledger | D1, D2, D4 |
| Worker de Transacciones | Recurrentes, conciliación, reportes y relay del outbox | D2 |
| Servicio de Notificaciones + BD | Push, email y SMS fuera de la transacción | D1, D2 |
| Bus de mensajes | Integración asíncrona con outbox e inbox | D1, D2, D4 |

### Nivel 3 · Componentes
| Servicio | Diagrama |
|---|---|
| Transacciones (API) | ![Transacciones](../diagramas/png/03-componentes-transacciones.png) |
| Worker de Transacciones | ![Worker](../diagramas/png/04-componentes-worker.png) |
| Identidad | ![Identidad](../diagramas/png/05-componentes-identidad.png) |
| Clientes y Tenants | ![Clientes](../diagramas/png/06-componentes-clientes.png) |
| Notificaciones | ![Notificaciones](../diagramas/png/07-componentes-notificaciones.png) |

### Vistas complementarias
- **Despliegue (Azure):** zonas de disponibilidad, réplica síncrona del ledger y región secundaria. ![Despliegue](../diagramas/png/08-despliegue.png)
- **Dinámica, transferencia P2P con step-up (E3 y D4):** ![P2P](../diagramas/png/09-dinamico-p2p-stepup.png)
- **Dinámica, webhook duplicado (D4):** ![Webhook](../diagramas/png/10-dinamico-webhook.png)

## 5.7 Trazabilidad del diseño
| Driver | Elementos que lo cumplen | ADR | Riesgos |
|---|---|---|---|
| D1 Disponibilidad | BD del Ledger zona redundante, ≥ 2 réplicas por zona, Circuit Breaker, Outbox, región DR | 002, 003, 008 | R-01, R-02, R-03, R-11 |
| D2 Desempeño | Worker separado, bus, réplica legible, caché de configuración, rate limiting | 003, 005 | R-04, R-08 |
| D3 Seguridad | Step-up, Device Registry, JWT corto, auditoría append-only | 006 | R-05, R-06, R-13 |
| D4 Consistencia | Idempotency Filter, Webhook Inbox, Ledger de doble entrada | 003, 004 | R-07, R-09 |
| D5 Configurabilidad | Tenant Configuration Module, caché por evento, RLS | 007 | R-10 |

## 5.8 Análisis del diseño (paso 7 de ADD)
- **Cubierto:** E1 ante falla de nodo o zona; E2 por eliminación de la contención; E3 con step-up local; E4 y E5 por diseño.
- **Abierto, pasa a la sección 7:** DR entre regiones, región aceptada por el regulador, tier del bus, medición, migración de saldos del legacy y capacidad del equipo.
- **Pendiente:** validar el diseño con una revisión de otra persona (risk storming sobre estos diagramas) y con un ejercicio de failover y una prueba de carga que verifiquen E1 y E2.
