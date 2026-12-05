# Bitácora del proyecto final — WallPay

Archivos del proyecto: `../swa-final-project/` (enunciado e instrucciones) y `../swa-final-project/documentos/` (un .md por sección).

## Estado por sección

| # | Sección | Estado | Última revisión | Pendientes clave |
|---|---|---|---|---|
| 1 | Contexto del problema | Borrador | 2026-11-21 (reestructura) | Validar OB1–OB5 y restricciones R1–R5 🧪 |
| 2 | Identificación de atributos de calidad (top 5) | Borrador | 2026-12-02 | Top 5 enfocado en disponibilidad; confirmar con la pareja |
| 3 | Escenarios de atributos de calidad (3) | Borrador | 2026-12-02 | Validar SLA 99,95% y cifras de ataque de E3 |
| 4 | Tácticas y patrones | Borrador | 2026-12-02 | — |
| 5 | Diseño ADD (drivers ≤5, conceptos, C4) | Borrador | 2026-12-02 | Validar DSL con Structurizr |
| 6 | Decisiones (≥5 ADR) | Borrador | 2026-11-30 | 9 ADR en estado Propuesto; falta aprobación |
| 7 | Análisis de riesgos (matriz + mitigación) | Borrador | 2026-12-02 | Lluvia de riesgos con otra persona; dueños reales |
| 8 | Presentación (≤20 min) | Borrador | 2026-11-30 | Construir diapositivas y ensayar |

Estados: Sin empezar · Borrador · En revisión · Listo

## Revisiones
<!-- Una entrada por revisión: fecha, sección, calificación estimada, hallazgos, acciones. -->

### 2026-11-21 — Secciones 1, 2 y 3 (reestructuración con el método del curso)
- **S1:** reordenada como Entendimiento del negocio (2-fundamentos, diap. 29) + Kata (1-caracteristicas, diap. 23) + QAW paso 1 (1-asr, diap. 18). Nuevos: problem statement, objetivos de negocio OB1–OB5, stakeholders, restricciones R1–R5. AS-IS, TO-BE y análisis crítico pasan a 1.7 (contexto adicional).
- **S2:** método R&F: tres criterios (diap. 5), preocupaciones del dominio → características (diap. 19), explícitas amarradas a cada RF (diap. 27), implícitas, clasificación R&F + ISO 25010, worksheet (diap. 29), otras consideradas y trade-offs (diap. 15). "Integridad" pasa a llamarse **consistencia transaccional**; #5 = **configurabilidad multi-tenant** (escalabilidad pasa a otras consideradas).
- **S3:** escenario general → concreto (frase) → tabla de 6 partes; mini árbol de utilidad. Corregidos: E2 con 60 TPS anclado al pico de 45 TPS; ambiente "carga pico" en lugar de "sobrecarga"; tácticas fuera de las respuestas; 99,9% fuera de la medida de E1; medida de E3 que sí se puede probar. E3 se mantiene como seguridad.
- **Siguiente paso:** ajustar la sección 4 para que cada táctica cite su escenario (E1–E3) y el nombre de la táctica en el árbol del mazo.

### 2026-11-21 — Restricción de infraestructura: migración a Azure
- Decisión del caso (🧪): AS-IS on-premise en 1 DC → TO-BE migra a **Microsoft Azure** (la empresa de desarrollo opera todo su ecosistema allí). R1 reescrita; nueva R1a (residencia de datos por isla, **sin validar**).
- S1: problem statement con el riesgo de *lift-and-shift*; observación #7 en el análisis crítico; la tabla de dirección propuesta ahora mapea cada componente a un servicio de Azure y al escenario que lo motiva. Cosmos DB y Fabric marcados como candidatos a descartar (sin escenario que los motive → Vasa).
- S2: nueva fila explícita con las características cloud (diap. 10); recuperabilidad ajustada.
- Pendiente: decidir si se descartan Cosmos DB y Fabric; definir la región y el DR entre regiones (riesgo para la sección 7); ADR "Azure como plataforma" en la sección 6.

### 2026-11-21 — Alcance geográfico: Curazao
- Decisión del caso (🧪): hoy WallPay opera **solo en Curazao**; la expansión a otras islas del Caribe queda planeada. Se eliminó "5 islas" en S1, S2 y S3 (E2).
- Pendiente: revisar si 92.000 usuarios registrados y 38.000 MAU son creíbles para una sola isla de ~150.000 habitantes.

### 2026-11-21 — Fuera el SLA; disponibilidad como confianza del usuario
- Decisión: no hay un SLA formal (el despliegue on-premise nunca lo pactó). OB1 pasa a "recuperar la confianza eliminando las caídas recurrentes" (~10 h/mes). En S2, disponibilidad pasa de explícita a **implícita**.
- OB2 y E2 incluyen las festividades (diciembre, Carnaval 🧪) como picos.
- Pendiente: definir con el negocio una meta interna de horas de caída al mes para medir OB1.

### 2026-11-21 — Idioma
- Decisión (🧪): hoy solo inglés; los demás idiomas se agregan de forma paulatina. Actualizados 1.1, R5 y la fila de localización en S2 (sigue en "otras consideradas").

### 2026-11-21 — Métricas: la empresa no mide nada
- Se eliminaron las cifras inventadas que parecían medidas (p95 de 6,8 s, 98,6%, ~0,8% de webhooks, ~10 h/mes). La fuente ahora es el **reporte del PO** 🧪: ~6 caídas al día de 20–30 min → 60–90 h/mes → ~88–92% de disponibilidad estimada.
- Nuevo hallazgo en 1.6: no hay instrumentación (APM, métricas). La observabilidad se refuerza en S2 como implícita.
- Pendiente: decidir si la observabilidad entra al top 5 (frente a la configurabilidad) y agregar una "línea base de medición" como requisito previo de los escenarios.

### 2026-11-21 — Fuera los TPS inventados
- Eliminados 45 TPS, 40 TPS y 0,5 TPS (S1, S2 y E1). El síntoma queda como "en los picos se evidencia demasiada lentitud en transferencias y recargas dentro de la app" (PO) 🧪.
- E2: 60 TPS queda como **carga objetivo de diseño** 🧪 (sin línea base), y la medida se toma sobre transferencias y recargas.
- Pendiente: el dato de ~1,3 M transacciones al mes y los usuarios (92.000 / 38.000) siguen siendo estimaciones 🧪 sin respaldo; revisarlos con el mismo criterio.

### 2026-11-21 — Términos de la S2 validados contra las diapositivas
- Cada característica lleva ahora la columna "En el curso" (diap. de R&F, ISO 25010 o mazo de Bass).
- Corregidos: "consistencia transaccional" → *Consistency* (diap. 14, ISO Functional Correctness); "capacidad de migración / upgradeability" → *Replaceability* (ISO, diap. 13); términos cloud con su nombre exacto (diap. 10); fuera las categorías R&F asignadas a términos que no están en las diap. 6–12 (interoperabilidad, observabilidad, auditabilidad, tolerancia a fallas).

### 2026-11-21 — Volumen real del caso (Curazao)
- ✅ ~900 usuarios finales (en descenso), 22 negocios que lo han usado, 9 agentes y 6 operadores de back-office. Eliminados 92.000/38.000, 1.400/260, ~1,3 M txn/mes y ~18.000 recurrentes; las transacciones y los recurrentes quedan "sin dato".
- La caída de usuarios entra al problem statement y a la evidencia de OB1.
- **Inconsistencia abierta:** E2 (60 TPS) y la dirección propuesta (Service Bus, Redis, Container Apps con varias zonas) están sobredimensionadas para ~900 usuarios. Hay que redefinir E2 y revisar el Vasa con la carga real.

### 2026-11-21 — E2 a escala real y dirección propuesta sin Vasa
- E2 (opción A): ráfaga de ~150 transferencias/QR/recargas en 5 min al mediodía de la quincena, con el batch en la misma BD. Medida: p95 ≤ 1,5 s, p99 ≤ 3 s, 0 fallidas, 0 caídas. La causa es la **contención**, no el volumen. Árbol de utilidad: desempeño baja a (H, M).
- 1.7.3: cada componente se justifica por disponibilidad, contención o consistencia, no por volumen. Redis se suma a Cosmos DB y Fabric como candidato a descartar.
- Pendiente: S4, tácticas de desempeño de **gestión de recursos y prioridad** (3-desempeno), no de escalado.

### 2026-11-21 — S1 limitada al alcance del enunciado
- Se eliminó 1.7.3 (análisis crítico, matiz sobre bases relacionales y dirección propuesta con servicios de Azure). El problem statement ya no evalúa la reescritura. 1.7 queda solo con AS-IS y TO-BE de la empresa.
- El texto eliminado se guarda abajo para reutilizarlo en S5 (ADD), S6 (ADR) y S7 (riesgos).

#### Material reservado (antes 1.7.3 de S1)

#####  Análisis crítico de la propuesta (postura del autor)
La reescritura **cambia el stack, no el modelo arquitectónico**.

| # | Observación | Riesgo |
|---|---|---|
| 1 | Comunicación **síncrona HTTP** entre servicios; replicación de tenants y usuarios por push HTTP con reintentos | Sigue siendo un monolito distribuido: si un servicio cae, los demás se degradan en cascada |
| 2 | El servicio de **Transacciones concentra** ledger, tarifas, pagos, alcancías, programados y recurrentes | *Hotspot* que no se puede escalar por partes. El batch de recurrentes compite con los pagos en tiempo real |
| 3 | **Una sola base relacional por servicio para todo**: OLTP, jobs, notificaciones, reportes | Contención en los picos. Los reportes y los jobs bloquean la base que procesa el dinero |
| 4 | Multi-tenancy en **base compartida** con filtros de ORM | *Noisy neighbor* entre tenants (islas), y un bug en un filtro expone datos de otro tenant |
| 5 | Notificaciones **dentro de la transacción de negocio** | La falla de un proveedor externo (push o email) afecta operaciones de negocio |
| 6 | **Tokens de 24 h** | Ventana de ataque amplia si se roba un token |
| 7 | Migración a Azure sin cambiar el modelo (*lift-and-shift*): una sola instancia por servicio y en una sola zona 🧪 | Se paga la nube sin ganar disponibilidad: los puntos únicos de falla (BD, nodo de cron) se mueven tal cual |

**Matiz importante (postura defendible):** el problema **no es usar bases relacionales**. Para el **ledger**, una base relacional con ACID y doble entrada es el estándar de la industria. El problema es **usar una única base relacional para todo** y **acoplar los servicios por HTTP síncrono**.

**Dirección propuesta:** arquitectura **orientada a eventos con persistencia políglota**.

Cada componente debe responder a un escenario (sección 3). Si ninguno lo motiva, es candidato a descartar, para no caer en el antipatrón del *Vasa* (1-caracteristicas-de-arquitectura, diap. 17).
Con **~900 usuarios** ✅, **ningún componente se justifica por volumen**: cada uno tiene que responder a la disponibilidad (E1), a la contención (E2) o a la consistencia.

| Componente | Servicio de Azure propuesto 🧪 | Para qué | Qué lo motiva |
|---|---|---|---|
| Ledger | Azure SQL Database (relacional, append-only, ACID, doble entrada), *zone-redundant*, con réplicas síncronas | El dinero, sin punto único de falla | E1 (RPO = 0, failover ≤ 60 s), por las caídas y no por volumen |
| Mensajería con Transactional Outbox | Azure Service Bus | Desacoplar los servicios para que la caída de uno no tumbe a los demás; procesar los webhooks de forma idempotente; sacar notificaciones y recurrentes del camino del pago | E1, consistencia y E2 (contención) |
| Cómputo de los 3 servicios | Azure Container Apps, con ≥ 2 réplicas en zonas distintas | Eliminar los puntos únicos de falla: redundancia, no escalabilidad | E1 |
| Réplica de lectura para reportes | Réplica de solo lectura de Azure SQL | Reportes y conciliación sin competir con los pagos | E2 (contención) |
| Redis | — | Caché, idempotency keys y rate limiting. Con ~900 usuarios, las idempotency keys y los límites caben en Azure SQL | — Ninguno por volumen: **candidato a descartar** |
| Base documental | Azure Cosmos DB | Perfiles, payloads de KYC y configuración por tenant | — Ninguno: **candidato a descartar** |
| Almacén analítico | Microsoft Fabric, alimentado por CDC | Analítica histórica | — Ninguno: **candidato a descartar** (la réplica de lectura cubre los reportes) |

_Fuera del material:_ los servicios de Azure no están en las diapositivas. Lo que sí está en el curso son las características cloud que justifican usarlos: *zone-based availability*, *on-demand elasticity* y *region-based privacy and security* (1-caracteristicas-de-arquitectura, diap. 10).

### 2026-11-21 — S1 sin métricas ni arquitectura actual/propuesta
- Por decisión del usuario se eliminaron 1.6 (estadísticas y métricas de uso) y 1.7 (AS-IS y TO-BE de la empresa). **Ojo:** el enunciado exige "estadísticas o métricas de uso" en la sección 1; queda pendiente reponerlas de otra forma.
- El texto eliminado se guarda abajo.

#### Material reservado (antes 1.6 y 1.7 de S1)

#### 1.6 Estadísticas y métricas de uso

> **Hallazgo:** la empresa **no mide** la plataforma: no tiene APM, ni métricas de latencia, disponibilidad o errores 🧪. Las cifras de usuarios vienen del negocio, las de calidad del reporte del Product Owner, y el volumen transaccional no se conoce. Esto es un problema de arquitectura en sí mismo: sin medición no se puede verificar ninguna medida de respuesta (2-escenarios-de-atributos-de-calidad, diap. 7).
| Métrica | Valor |
|---|---|
| Backlog | 22 épicas, ~210 features/historias ✅ |
| Islas (tenants) activas | 1 (Curazao); expansión planeada a otras islas del Caribe 🧪 |
| Usuarios finales (personas) | **~900, con tendencia a la baja** ✅ |
| Negocios / agentes / operadores de back-office | 22 negocios que lo han usado / 9 agentes / 6 operadores en Curazao ✅ |
| Transacciones al mes | **Sin dato: no se mide** |
| Latencia de transferencias y recargas | **No se mide.** En los picos (días 15 y 30, sobre todo al mediodía, y en festividades como diciembre y Carnaval) se evidencia **demasiada lentitud** en las transferencias y recargas dentro de la app 🧪 |
| Disponibilidad | **No se mide.** El PO reporta **~6 caídas al día de 20–30 min** 🧪 → 2–3 h diarias, 60–90 h al mes, **disponibilidad estimada de ~88 a 92%**. No hay un SLA formal pactado 🧪 |
| Webhooks duplicados o perdidos | **No se mide.** Se detectan por reclamos de doble cobro y en la conciliación (callbacks de Shufti y CyberSource) 🧪 |
| Rate limit del gateway | 100 solicitudes por minuto por IP ✅ |
| Vida del token de acceso | 1.440 min (24 h) ✅ |
| Caché de plantillas de notificación | 60 s por tenant ✅ |
| Pagos recurrentes por batch nocturno | **Sin dato: no se mide** |

---

#### 1.7 Arquitectura actual y propuesta de la empresa
Es el "contexto adicional" de la Kata (1-caracteristicas-de-arquitectura, diap. 23): lo que no está en los requisitos pero condiciona el análisis.

####### 1.7.1 Arquitectura actual (AS-IS)
- Backend en **Laravel (PHP)** ✅, desplegado **on-premise** en un **único datacenter**, sin sitio alterno de recuperación 🧪.
- Se pensó como microservicios (Onboarding/Clientes, Login/Identidad, Transacciones y un portal de administración), pero funciona como un **monolito distribuido**:
  - llamadas **HTTP síncronas** entre servicios;
  - reglas de negocio compartidas y despliegues coordinados;
  - bases de datos relacionales **sin réplica** ni failover 🧪.
- Los procesos en segundo plano (pagos programados y recurrentes, contribuciones a alcancías, reintentos) corren como **cron jobs en un solo nodo** ✅/🧪.
- Integraciones: **CyberSource** (tarjetas y 3DS), **Shufti** (KYC), **Twilio** (SMS/OTP), email y push.

**Síntomas observados:**
- Degradación de la latencia en **días de pago** (quincena y fin de mes), en **festividades** (diciembre, Carnaval) 🧪 y durante campañas.
- **Caídas totales** cuando falla la base de datos o el nodo de cron.
- Webhooks de CyberSource y Shufti **perdidos o procesados dos veces**, con riesgo de doble cobro o saldo descuadrado.
- **Cada tenant nuevo obliga a cambiar código** y a hacer despliegues coordinados, lo que frena la expansión a otras islas.

####### 1.7.2 Arquitectura propuesta por la empresa (TO-BE)
Reescritura en **.NET 10** con:
- **3 microservicios**:
  - **Onboarding/Clientes**: perfiles, KYC, contactos, alcancías, notificaciones, administración de tenants;
  - **Identidad/Login**: autenticación, tokens, dispositivos;
  - **Transacciones**: ledger, tarifas, pagos, recargas, retiros, programados.
- **Frontend web en React Router 8** ✅.
- **Migración de la infraestructura a Microsoft Azure**, porque la empresa de desarrollo opera todo su ecosistema allí 🧪.
- **1 API Gateway** (reverse proxy) con enrutamiento por prefijo y **rate limiting por IP** (100 solicitudes por minuto) ✅.
- **Una base de datos relacional (SQL Server) por servicio** ✅.
- **Jobs en segundo plano** con un scheduler persistido en la misma base de datos del servicio ✅.
- **Multi-tenancy con base de datos compartida**: filtro por `tenant_id` a nivel de ORM, con el tenant resuelto por claim JWT, header o dominio ✅.
- Sincronización del catálogo de tenants y de usuarios entre servicios mediante **push HTTP**, con una tabla de mensajes fallidos y reintentos (consistencia eventual "artesanal") ✅.
- Tokens de acceso JWT con **vida de 24 h** ✅.
- Notificaciones: el envío ocurre **dentro de la transacción de base de datos**, y si un canal falla se hace rollback. Las plantillas se cachean 60 s por tenant ✅.

### 2026-11-21 — S1: métricas cortas y stakeholders por perfil
- 1.3 describe el perfil de cada stakeholder, sin cantidades (se quitaron 900 / 22 / 9 / 6 de S1; la tendencia a la baja de usuarios se mantiene).
- Nueva 1.6, una tabla corta solo con datos del caso o reportados por el PO, más una fila explícita de "No se mide".
- Pendiente: E2 (S3) todavía usa "~900 usuarios" para justificar la ráfaga de ~150 transacciones; decidir si se mantiene.

### 2026-11-21 — Sin citas al curso en el entregable
- Se quitaron de S1–S3 todas las referencias a diapositivas, mazos y ejemplos del curso, y las notas de revisión. S2 se reescribió con una columna "Categoría" en lugar de "En el curso".

### 2026-11-30 — Secciones 5 a 8 (primer borrador) y diagramas C4 en DSL
- **S5:** ADD con 5 drivers (D1–D5 = E1, E2, E3 + consistencia y configurabilidad), 6 iteraciones, estilo **basada en servicios** (4 servicios, bus gestionado). C4: contexto, contenedores, 5 vistas de componentes, despliegue en Azure y 2 dinámicas. Fuente: `diagramas/workspace.dsl`; PNG en `diagramas/png/` (render propio con Graphviz, no Structurizr).
- **S6:** 9 ADR (estilo, Azure SQL BC, Service Bus + outbox/inbox, idempotencia + ledger, Worker, step-up, multi-tenancy con RLS, Container Apps, observabilidad). Todos "Propuesto".
- **S7:** 15 riesgos (P×I, escala 1–9), evaluación por criterio × componente (total 66; filtrada 36), 4 temas de riesgo y mitigación de todos (todos son medios o altos).
- **S8:** guion de 14 diapositivas en 20 min, evaluación estilo ATAM (árbol de utilidad, sensibilidad, trade-offs) y 9 preguntas probables del comité.
- **Inconsistencias abiertas:** (1) S4 aún propone Redis, CQRS, Kafka, Saga y Ledger/Payments separados, que S5 descarta; (2) E4 y E5 están solo en S5, no en S3; (3) los servicios y niveles de Azure y las cifras 🧪 no se han validado; (4) el DSL no se ha validado con Structurizr (no había Java 17+ y se denegó descargarlo).
- **Verificación contra el curso:** hecha para ADD (7 pasos, drivers), C4 (4 niveles + dinámico y despliegue), ADR (campos), matriz de riesgos (1–9) y árboles de tácticas de disponibilidad, desempeño y seguridad. Lo que no está en el material (servicios de Azure, RLS, service-based como referencia) quedó marcado "fuera del material".

### 2026-11-30 — Fuera la distinción ✅/🧪 del contenido
- Decisión del usuario: el caso se trata como real. Se eliminaron las marcas ✅/🧪 y la leyenda de todos los archivos de `documentos/` (y del README de `diagramas/`); en 1.5 y 1.6 se quitaron las columnas "Origen" y "Fuente" (la mención "reporte del PO" se conservó en el valor) y se quitaron las frases del tipo "sin validar" o "fuera del material".
- Las secciones históricas de esta bitácora conservan las marcas. `01-instrucciones-proyecto.md`, `CLAUDE.md` y el skill siguen pidiendo la leyenda: están sin tocar a la espera de tu decisión.

### 2026-11-30 — ADR del estilo reforzado (pedido del profesor)
- El profesor espera ver el ADR de elección del estilo con alternativas y justificación. ADR-001 ahora tiene: 5 criterios de decisión derivados de los drivers, tabla de los 8 estilos con sus calificaciones (costo, simplicidad, tolerancia a fallos, respuesta, desplegabilidad, evolutividad), el motivo de cada descarte y la decisión híbrida (basada en servicios + broker).
- S5.3 apunta al ADR-001; S8 le dedica 2 min (diap. 7) y suma la pregunta "¿por qué ese estilo?" (los tiempos siguen sumando 20 min).

### 2026-12-01 — S1: verificación del cambio propuesto (conectividad y síntoma diario)
- Aclaración del usuario: el acceso falla todos los días, no solo en picos; el síntoma es "entra pero tarda o falla a mitad de la operación" (distinto de las caídas totales). Idea del usuario: la conectividad del Caribe puede contribuir.
- Verificado contra el curso: la estructura de S1 (problem statement, restricciones, objetivos, stakeholders) coincide con Entendimiento del negocio (2-fundamentos, diap. 29) y con el paso 1 del QAW (1-asr, diap. 18). Los atributos ligados caen en ISO 25010: Time Behaviour (Performance Efficiency), Availability y Fault Tolerance (Reliability), Functional Correctness (Functional Suitability).
- Propuesta pendiente de aprobación (no aplicada a `documentos/`): reformular síntoma diario vs. picos en 1.1 y 1.6; reintentos como posible causa de doble cobro en OB5; nueva R6 de conectividad variable como hipótesis; más filas en "No se mide" (latencia del cliente, operaciones interrumpidas, reintentos).

### 2026-12-01 — Nueva carpeta `entregables/`
- `entregables/wallpay-documento.md`: versión legible y única de las 8 secciones, con los 10 diagramas C4 en `entregables/diagramas/`. `documentos/` sigue siendo la fuente de trabajo.
- Adaptación: sin la columna ISO/IEC 25010, sin estados ni notas de borrador, sin referencias al repo; S8 solo con estructura de 20 min y evaluación (sin guion por diapositiva, preguntas del comité ni checklist).
- S4 reconstruida desde las iteraciones de S5 (el borrador de `documentos/04` aún propone Redis, CQRS, Kafka y Saga, que S5 descarta). E4 y E5 quedan referenciados desde S2 y S3 hacia 5.2.
- No incluye los cambios propuestos de conectividad y síntoma diario (pendientes de aprobación). Quedan en `documentos/` marcas sueltas "/" por limpiar (p. ej. 5.1, ADR-002, ADR-004, ADR-005, ADR-008).

### 2026-12-01 — Cambios aprobados aplicados (S1 y S2)
- S1 (`documentos/01` y `entregables/`): síntoma diario separado de los picos (1.1, 1.6), reintentos como posible causa de doble cobro en OB5 (hipótesis), nueva R6 de conectividad variable (Entorno, hipótesis a medir) y más filas en "No se mide".
- S2: quitada la columna ISO/IEC 25010 de 2.3 y 2.4 y la nota asociada; la fila de Desempeño refleja el síntoma diario.
- Pendiente: decidir si `01-instrucciones-proyecto.md` y el skill dejan de pedir ISO/IEC 25010; los escenarios de la S3 aún miden solo el pico (falta un escenario o medida para operación normal y reintento seguro).

### 2026-12-01 — Escenario E6 (reintento seguro con red degradada)
- Nuevo E6 en S3 (`documentos/03` y `entregables/`): consistencia ante una operación interrumpida y reintentada con la misma Idempotency-Key, en operación normal. Medida: 0 duplicados, reintento p95 ≤ 1,5 s, estado consultable en ≤ 3 s, clave ≥ 24 h 🧪 (cifras a validar al medir).
- D4 pasa a cubrir E4 y E6; S5 iteración 3 suma la consulta de estado por clave. Se nombró E6 (no E4) porque E4 y E5 ya existen en S5.2.
- Pendiente: `documentos/04` sigue desalineado (Redis, CQRS, Kafka, Saga); el entregable sí tiene la fila de E6 en S4. Revisar si ADR-004 debe mencionar la consulta de estado y el reintento del cliente.

### 2026-12-01 — ADR-004 con reintento del cliente y S4 alineada
- ADR-004 (`documentos/06` y `entregables/`): contexto con el reintento tras un corte de red (E6), consulta del estado de la operación por Idempotency-Key, claves ≥ 24 h y prueba de reintento tras corte simulado.
- `documentos/04` reescrita desde la S5 (ya no propone Redis, CQRS, Kafka, Saga ni Ledger/Payments separados); ahora incluye E4, E5 y E6 y coincide con el entregable. Se resolvió la inconsistencia (1) del 2026-11-30.

### 2026-12-02 — Correcciones de `notas-para-claude.txt` (S1–S8 y entregable)
- **SLA:** 99,95% mensual del flujo de pagos, definido por la empresa de desarrollo (R7, E1, D1, ADR-002/009). Reemplaza la decisión del 2026-11-21 de no tener SLA.
- **CAP / Vasa:** enfoque en disponibilidad. Consistencia sale del top 5 y de los drivers (queda como requisito funcional de RF3); entra observabilidad como #5. Drivers: D1 disponibilidad, D2 desempeño, D3 seguridad, D4 configurabilidad, D5 observabilidad.
- **Solo 3 escenarios:** eliminados E4, E5 y E6.
- **E3:** hasta 1.000 RPM desde 10 IP, límites por IP y por cuenta, dimensionamiento con la ley de Little (L ≈ 33).
- **S4:** reescrita solo para E1–E3, explicando cada táctica (qué hace, uso, medida) y los patrones con su costo.
- **C4:** eliminadas la vista de despliegue y las dos dinámicas, que no se pidieron.
- **S7:** matriz recalculada (total 59; filtrada 36).
- **Verificación contra el curso:** nombres y ramas de las tácticas, patrones (Redundant Spare, Circuit Breaker, Throttling, Load Balancer, Security Gateway), tabla de "nueves" y ejemplo de SLA. Fuera del material: ley de Little, Outbox, Idempotency Key, step-up.
- **Pendiente:** preparar la pregunta "disponibilidad frente a RPO = 0"; el ADR-001 conserva la transacción local del pago como criterio (RF3).

### 2026-12-02 — Verificación de S5 y ADR-001 sobre `correcciones-revision`
- Una primera verificación se hizo por error sobre `main` (versión anterior); quedó en la rama `respaldo-cambios-main-2026-12-02` y solo se trajo lo vigente.
- Aplicado en `documentos/` y `entregables/`: cuantos y "basada en espacio" (9 estilos, también en S8); frase de costo de SOA; variante de base por dominio justificada; objetivo, elementos e interfaces en las iteraciones ADD; Heartbeat descrito como señal que emite el componente; vistas de componentes de Identidad, Clientes y Notificaciones completadas; mazo 4-seleccion en la tabla del skill.
- Deducido, no tomado de las tablas por estilo: el costo $$$$$ de basada en espacio (matriz de selección, otra escala).

- Por pedido del usuario: se eliminaron `diagramas/dot/` y `entregables/diagramas/` (PNG duplicados). El entregable enlaza a `../diagramas/png/` y `render.py` ya no guarda el DOT.

### 2026-12-04 — Carpeta final `entregable/`
- `entregable/`: `README.md` (documento sintetizado de las ocho secciones y anexo de evolución), `diagramas-c4/` (PNG y DSL) y `presentacion/`. Se eliminó `entregables/` (versión larga, recuperable desde git).
- `diagramas-c4/` es una copia de `diagramas/`: si se regeneran los diagramas, hay que volver a copiarlos.
- El `.zip` para subir queda ignorado por git.

### 2026-12-04 — Presentación y guion
- La presentación ya no muestra quién habla ni reloj, y sus notas y vista del presentador salieron del entregable.
- `guion/index.html` (no se entrega): texto por diapositiva y paso, preguntas del comité y sincronización con la presentación.
