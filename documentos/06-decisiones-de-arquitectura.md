# 6. Decisiones de arquitectura

> Proyecto WallPay · [Índice](README.md)

_Estado: borrador. Todos los ADR están en estado **Propuesto**: la aprobación es del equipo y, si aplica, del comité._

Nueve decisiones tomadas en el diseño de la sección 5. Cada ADR usa: **Título, Estado, Contexto (con alternativas), Decisión, Consecuencias, Cumplimiento y Notas**. La decisión se escribe en voz afirmativa y con su justificación técnica y de negocio.

## Índice
| ADR | Decisión | Driver | Iteración |
|---|---|---|---|
| 001 | Arquitectura basada en servicios con cuatro servicios de dominio | Todos | 0 |
| 002 | Azure SQL Business Critical, zona redundante, para el ledger | D1 | 1 |
| 003 | Mensajería asíncrona con Azure Service Bus, outbox e inbox | D1, D2, D4 | 1, 2 |
| 004 | Idempotencia y ledger de doble entrada append-only | D4 | 3 |
| 005 | Trabajo diferido en un Worker a baja prioridad | D2 | 2 |
| 006 | Step-up con un segundo factor que no es SMS y tokens de corta vida | D3 | 4 |
| 007 | Multi-tenancy en base compartida, con seguridad a nivel de fila y configuración por evento | D5 | 5 |
| 008 | Azure Container Apps con al menos dos réplicas en zonas distintas | D1 | 0, 1 |
| 009 | Observabilidad con OpenTelemetry y Azure Monitor desde el primer día | Todos | transversal |

---

## ADR-001. Arquitectura basada en servicios con cuatro servicios de dominio
**Estado:** Propuesto

**Contexto.** La plataforma actual es un monolito distribuido: llamadas HTTP síncronas, despliegues coordinados y una base sin réplica. La empresa ya reescribe en .NET 10 con tres servicios (Onboarding/Clientes, Identidad y Transacciones). Hay ~900 usuarios y una base que desciende, y el equipo no mide la plataforma. Alternativas:
1. **Monolito modular:** el más barato, pero un solo proceso y una sola unidad de falla: no aísla las notificaciones ni los jobs de los pagos (D1, D2) y desecha la reescritura en curso.
2. **Microservicios finos** (por ejemplo, Ledger y Payments separados): cada servicio con su base y despliegue. El costo y la operación son los más altos, los pagos pasarían a sagas y el equipo todavía no tiene observabilidad.
3. **Basada en servicios:** pocos servicios de dominio de grano grueso, ACID dentro de cada uno.

**Decisión.** Usaremos una **arquitectura basada en servicios** con cuatro servicios de dominio (Identidad, Clientes y Tenants, Transacciones y Notificaciones), una base por servicio y un API Gateway. El Servicio de Transacciones conserva ledger, tarifas, pagos y alcancías juntos para mantener el pago como una **transacción local**. Es la opción que cumple D1 y D2 con el menor costo: aísla fallas y escalas distintas sin pagar la complejidad de los microservicios, y conserva la reescritura en curso (tiempo de salida).

**Consecuencias.**
- (+) Una caída de Notificaciones o de Identidad no tumba la ruta de pagos. Costo y operación moderados.
- (+) Camino evolutivo: un servicio se puede partir después, con evidencia.
- (−) Servicios gruesos escalan en bloque. Cuatro servicios exigen contratos y pruebas de contrato.
- (−) Si un servicio crece, puede volverse un nuevo monolito; hay que vigilar el tamaño del Servicio de Transacciones.

**Cumplimiento.** Prueba de arquitectura en el pipeline (dependencias entre proyectos) que prohíba que un servicio lea la base de otro; revisión de diseño ante cualquier servicio nuevo.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Aprobación: pendiente. Revisión: si el equipo supera ~12 personas o un servicio necesita escalar o desplegar de forma independiente por evidencia medida.

---

## ADR-002. Azure SQL Business Critical, zona redundante, para el ledger
**Estado:** Propuesto

**Contexto.** E1 exige detectar la falla de la base del ledger en ≤ 10 s, recuperarse en ≤ 60 s y no perder transacciones confirmadas (RPO = 0). Hoy la base no tiene réplica ni failover/. La restricción R2 fija SQL Server. Alternativas:
1. **SQL Server en máquinas virtuales** con grupo de disponibilidad: control total, pero la empresa opera el failover.
2. **Azure SQL General Purpose zona redundante:** más barata, pero con almacenamiento remoto y sin réplica síncrona legible.
3. **Azure SQL Business Critical zona redundante:** réplicas síncronas en otras zonas con failover automático y una secundaria legible.
4. **Cosmos DB:** sin escenario que lo motive y sin el modelo relacional ACID que pide el ledger.

**Decisión.** Usaremos **Azure SQL Database Business Critical con zona redundante** para el ledger. La réplica secundaria síncrona sostiene RPO = 0 y el failover automático, y su lectura sirve a los reportes (D2). Una réplica asíncrona en otra región cubre el DR. Los demás servicios usan un nivel más económico, también zona redundante. Es la opción gestionada: la plataforma opera la réplica y el failover, no el equipo.

**Consecuencias.**
- (+) Cubre D1 ante falla de nodo o de zona sin código propio. Reportes sin competir con los pagos.
- (−) Costo más alto que General Purpose, relevante con una base en descenso. Hay que cuantificarlo.
- (−) El RPO entre regiones es mayor que cero (replicación asíncrona).
- (−) El RTO de ≤ 60 s se confirma con un failover forzado.

**Cumplimiento.** Ejercicio de failover forzado (chaos) en preproducción y luego trimestral, con medición de detección, RTO y transacciones perdidas; alerta si el retraso de réplica supera un umbral.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Los niveles de Azure dependen de la región elegida (R1a).

---

## ADR-003. Mensajería asíncrona con Azure Service Bus, outbox e inbox
**Estado:** Propuesto

**Contexto.** Hoy los servicios se sincronizan por push HTTP con reintentos y una tabla de fallos (consistencia eventual artesanal), y las notificaciones se envían dentro de la transacción, de modo que la falla de un canal revierte el negocio. Esto acopla la disponibilidad de todos (D1) y alarga el pago (D2). Alternativas:
1. **HTTP síncrono con reintentos** (el estado actual): simple, pero propaga fallas en cascada.
2. **Broker autoadministrado** (Kafka o RabbitMQ): potente, pero operarlo excede la necesidad y la capacidad del equipo.
3. **Broker gestionado** (Azure Service Bus) con **Transactional Outbox** del lado productor e **Inbox** idempotente del consumidor.

**Decisión.** Usaremos **Azure Service Bus** como broker de eventos entre servicios, con **outbox transaccional** en cada productor e **inbox idempotente** en cada consumidor. El evento se escribe en la misma transacción que el cambio de negocio y un relay lo publica al menos una vez. Las notificaciones y la configuración de tenants viajan por el bus, fuera del camino del pago. Es gestionado para no operar un broker, y resuelve la entrega confiable sin transacciones distribuidas.

**Consecuencias.**
- (+) La caída de un servicio o de un proveedor de notificaciones no afecta al pago. Entrega al menos una vez, sin pérdidas.
- (−) Consistencia eventual entre servicios: la configuración y las notificaciones llegan con retraso (meta ≤ 60 s).
- (−) Más piezas que operar y monitorear (colas de mensajes fallidos). Hay que elegir el nivel del bus: la zona redundante puede exigir un nivel más caro.
- (−) Los consumidores deben ser idempotentes.

**Cumplimiento.** Prueba automática de contrato por evento; prueba de que un mensaje entregado dos veces produce un solo efecto; alerta por profundidad de cola y de mensajes fallidos.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Descarta, por ahora, Kafka y la mensajería de eventos para el saldo en tiempo real.

---

## ADR-004. Idempotencia y ledger de doble entrada append-only
**Estado:** Propuesto

**Contexto.** Los webhooks de CyberSource y Shufti llegan perdidos o duplicados y producen reclamos de doble cobro y saldos descuadrados/ (OB5). Los reintentos de la app también pueden duplicar una orden. Alternativas:
1. **Bloqueos o transacciones distribuidas** entre servicios: caras y frágiles.
2. **Saga con compensaciones:** necesaria solo si el pago cruza servicios, lo que ADR-001 evita.
3. **Idempotencia + inbox + ledger inmutable** dentro del servicio, con transacción local.

**Decisión.** Exigiremos una **Idempotency-Key** en toda operación que mueva dinero, registraremos cada webhook en un **inbox** deduplicado por el id del evento y aplicaremos su efecto en la **misma transacción local**. El ledger será de **doble entrada y append-only**: las correcciones son asientos nuevos, nunca actualizaciones. Es la forma más simple de garantizar que el duplicado no produzca efecto y de conservar la trazabilidad que pide el regulador.

**Consecuencias.**
- (+) 0 dobles cobros por duplicado; trazabilidad completa y conciliación sencilla.
- (−) Tabla de claves e inbox que crecen: requieren retención y depuración.
- (−) El webhook fuera de orden necesita una máquina de estados del pago.
- (−) Los clientes (la app) deben generar y reusar la clave.

**Cumplimiento.** Prueba de propiedad en el pipeline: N entregas del mismo webhook producen un solo asiento; prueba de que ningún proceso hace UPDATE o DELETE sobre la tabla de asientos; conciliación diaria con el reporte del proveedor.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30.

---

## ADR-005. Trabajo diferido en un Worker a baja prioridad
**Estado:** Propuesto

**Contexto.** Los pagos recurrentes y programados, las contribuciones y los reportes corren como cron en un único nodo y compiten con los pagos por la misma base/. Con ~900 usuarios, la lentitud en los picos viene de la **contención**, no del volumen (E2). Alternativas:
1. **Escalar la base y el cómputo:** costo sin atacar la causa.
2. **Caché (Redis) y CQRS:** más piezas y consistencia eventual en el saldo, sin escenario que las motive.
3. **Separar el trabajo diferido** en un Worker con prioridad baja, colas acotadas y lotes pequeños, y mover los reportes a la réplica legible.

**Decisión.** Moveremos el trabajo diferido a un **Worker** propio, con un líder único por *lease* (sin cron en un nodo), lotes pequeños con concurrencia limitada que **ceden ante la carga de pagos en tiempo real**, y reportes sobre la réplica legible. La API de pagos tendrá rate limiting y no llamará a otros servicios durante el pago. Es la solución mínima que ataca la causa.

**Consecuencias.**
- (+) Los pagos no compiten con el batch; el batch ya no depende de un nodo único.
- (−) El trabajo diferido puede tardar más en los picos (meta ≤ 15 min).
- (−) Worker y API comparten la base del ledger: la contención se reduce, no desaparece (se vigila en R-04).

**Cumplimiento.** Prueba de carga en el pipeline con la ráfaga de E2 y el batch activo: p95 ≤ 1,5 s y p99 ≤ 3 s; alerta si el lote supera su ventana.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Si la medición muestra contención residual, se evalúan Redis o CQRS con evidencia.

---

## ADR-006. Step-up con un segundo factor que no es SMS y tokens de corta vida
**Estado:** Propuesto

**Contexto.** E3: un atacante con credenciales robadas (phishing o SIM swap) intenta vaciar la cuenta desde un dispositivo nuevo. Hoy los tokens duran 24 h, una ventana amplia. El SMS no sirve como segundo factor ante un SIM swap. Alternativas:
1. **OTP por SMS** como único refuerzo: vulnerable a SIM swap.
2. **Token de 24 h** sin refuerzo: ventana de ataque amplia.
3. **Step-up con segundo factor ligado al dispositivo** (biometría o aprobación en un dispositivo vinculado), **JWT de 15 min** y refresh rotable.

**Decisión.** Usaremos **step-up authentication** con un segundo factor **que no es SMS**, ligado a un dispositivo registrado, para toda operación de riesgo (dispositivo nuevo, beneficiario nuevo o monto alto). Identidad emite un *step-up token* firmado y ligado a la operación; el Servicio de Transacciones lo valida **sin llamar a Identidad** y decide el riesgo con datos locales. Los JWT durarán 15 min con refresh rotable. Es la forma de cumplir E3 sin crear una dependencia síncrona en el camino del pago.

**Consecuencias.**
- (+) El atacante sin el dispositivo no mueve fondos; menor ventana de exposición.
- (−) Más fricción para el usuario; reglas mal calibradas generan falsos positivos (R-05).
- (−) Recuperar una cuenta sin dispositivo exige un flujo más complejo.
- (−) La app debe soportar el segundo factor; Twilio queda solo para enrolamiento y recuperación.

**Cumplimiento.** Prueba de seguridad automatizada: una transferencia desde un dispositivo no vinculado sin step-up token siempre se rechaza; revisión de reglas con tasas de falsos positivos; auditoría inmutable de cada intento.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. La tecnología del segundo factor (llave de dispositivo, biometría) se define con el equipo móvil.

---

## ADR-007. Multi-tenancy en base compartida, con seguridad a nivel de fila y configuración por evento
**Estado:** Propuesto

**Contexto.** Cada isla es un tenant con tarifas, límites, moneda, idiomas y plantillas propios (OB3). Hoy cada tenant nuevo exige cambiar código y desplegar de forma coordinada. La empresa propone una base compartida con filtro por `tenant_id` en el ORM. Alternativas:
1. **Base de datos por tenant:** el mejor aislamiento, pero con una sola isla es costo y operación sin beneficio.
2. **Esquema por tenant:** complejo de migrar.
3. **Base compartida con `tenant_id`**, filtro global en el ORM y **seguridad a nivel de fila** en la base como segunda barrera, más **configuración por tenant versionada y propagada por eventos**.

**Decisión.** Usaremos **base compartida con `tenant_id`**, con filtro global en el acceso a datos y **seguridad a nivel de fila (RLS)** de SQL Server como defensa en profundidad. La configuración (tarifas, límites, flags, moneda, idiomas) vivirá como **datos versionados** en el Servicio de Clientes y se propagará por el bus a cachés locales. Una isla nueva es un alta de datos, sin cambios de código. Es la opción más barata que mantiene abierta la salida: los tenants grandes pueden pasar a una base propia.

**Consecuencias.**
- (+) Una isla nueva sin código ni despliegue; un bug de filtro ya no expone datos por sí solo.
- (−) *Noisy neighbor* entre tenants en una base compartida; el RLS tiene un costo de desempeño pequeño.
- (−) La configuración llega con retraso (meta ≤ 60 s).

**Cumplimiento.** Prueba automatizada que intenta leer datos de otro tenant y debe fallar en todas las capas; prueba de alta de un tenant de ejemplo solo con datos; revisión de todo código nuevo que acceda a datos sin pasar por el filtro.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Revisión: cuando un tenant supere un umbral de carga (a definir) o lo pida su regulador.

---

## ADR-008. Azure Container Apps con al menos dos réplicas en zonas distintas
**Estado:** Propuesto

**Contexto.** R1 fija Azure. En el estado actual un solo nodo de cron y una sola instancia por servicio son puntos únicos de falla/; migrarlos tal cual (*lift-and-shift*) paga la nube sin ganar disponibilidad. Alternativas:
1. **Una instancia por servicio** (lift-and-shift): sin redundancia.
2. **Kubernetes administrado (AKS):** flexible, pero con una carga operativa que cuatro servicios y este equipo no justifican.
3. **Azure Container Apps** con réplicas en varias zonas: contenedores gestionados con escalado y sondeos de salud.

**Decisión.** Desplegaremos los servicios en **Azure Container Apps** con **zona redundante y al menos dos réplicas** de cada uno en zonas distintas, con sondeos de salud y escalado por carga. Es la opción gestionada que elimina los puntos únicos de falla de cómputo con la menor operación.

**Consecuencias.**
- (+) Redundancia de cómputo y retiro automático de réplicas dañadas.
- (−) Duplica el costo mínimo de cómputo; el límite de escalado y las funciones disponibles dependen de la plataforma.
- (−) Dependencia fuerte de un proveedor (mitigada por usar contenedores estándar).

**Cumplimiento.** Verificación de despliegue como código: toda aplicación declara ≥ 2 réplicas y zona redundante; prueba que baja una réplica y mide que el servicio sigue respondiendo.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Región: por definir con el regulador (R1a).

---

## ADR-009. Observabilidad con OpenTelemetry y Azure Monitor desde el primer día
**Estado:** Propuesto

**Contexto.** La empresa no mide latencia, disponibilidad ni errores; los problemas se conocen por el Product Owner y por reclamos. Sin medición, ninguna medida de los escenarios (≤ 10 s, ≤ 60 s, p95 ≤ 1,5 s) se puede verificar, y una arquitectura distribuida sin trazas es más difícil de depurar. Alternativas:
1. **Seguir sin instrumentar:** E1 y E2 quedan sin verificar.
2. **Herramienta propietaria de un proveedor** por servicio: acopla el código al proveedor.
3. **OpenTelemetry** en todos los servicios, con exportación a Azure Monitor / Application Insights.

**Decisión.** Instrumentaremos todos los servicios con **OpenTelemetry** (trazas, métricas y logs con un id de correlación) y los exportaremos a **Azure Monitor / Application Insights**. Definiremos paneles y alertas con las medidas de E1 a E3 y una **línea base** antes del cutover. Es un requisito previo: sin medición no hay forma de saber si el diseño cumple.

**Consecuencias.**
- (+) Medidas verificables; correlación entre servicios; neutralidad frente al proveedor.
- (−) Costo de ingesta y almacenamiento; disciplina para no registrar datos sensibles.
- (−) Trabajo adicional en cada servicio.

**Cumplimiento.** Toda solicitud entrante lleva un id de correlación (prueba automática); un panel de E1 a E3 con alertas; revisión mensual de los datos medidos frente a las medidas de los escenarios.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30.
