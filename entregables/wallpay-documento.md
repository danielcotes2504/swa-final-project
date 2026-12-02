# WallPay: documento de arquitectura

**Proyecto final · Arquitectura de Software (PUJ)**
Caso: WallPay, billetera digital de Leeward Fintech Group (nombres enmascarados; los proveedores externos usan su nombre real).

## Contenido
1. [Contexto del problema](#1-contexto-del-problema)
2. [Identificación de atributos de calidad](#2-identificación-de-atributos-de-calidad)
3. [Escenarios de atributos de calidad](#3-escenarios-de-atributos-de-calidad)
4. [Tácticas y patrones](#4-tácticas-y-patrones)
5. [Diseño de arquitectura](#5-diseño-de-arquitectura)
6. [Decisiones de arquitectura (ADR)](#6-decisiones-de-arquitectura-adr)
7. [Análisis de riesgos](#7-análisis-de-riesgos)
8. [Evaluación de arquitectura (presentación)](#8-evaluación-de-arquitectura-presentación)

---

# 1. Contexto del problema

## 1.1 Descripción del negocio y problema
- **WallPay** es una **billetera digital y plataforma de pagos móviles** al estilo de Wise o Revolut, a escala regional.
- Se lanzó hace **un año** y hoy opera **solo en Curazao**.
- El plan de negocio es **desplegarse después en otras islas del Caribe**, cada una con su propio regulador, su moneda y su configuración.
- Cada isla opera (u operará) como un **tenant** (institución o marca blanca) con su propia configuración de tarifas, límites, contenido, plantillas de notificación y moneda.
- Idioma de operación: por ahora **solo inglés**. Se planea agregar otros idiomas de forma paulatina (por ejemplo, neerlandés y papiamento en Curazao, o el idioma de cada isla nueva).
- Tipos de cliente: **personas, negocios, comercios y agentes**. Los agentes son puntos físicos que recargan saldo en efectivo y cobran comisión.

**Problema.** WallPay opera en Curazao sobre un monolito distribuido on-premise cuyo servicio se degrada **todos los días**: las operaciones tardan o se interrumpen a mitad de camino, y empeora los días de pago (15 y 30) y en festividades. Además sufre **~6 caídas totales al día, de 20 a 30 min cada una** (2–3 h diarias, según el Product Owner), cuando falla la BD o el nodo de cron. Cuando una operación se interrumpe, el usuario no sabe si se cobró y la repite, lo que alimenta los dobles cobros. Eso erosiona la confianza de los usuarios: la base de usuarios **está disminuyendo**. Además, procesa webhooks duplicados que generan dobles cobros, y su diseño exige cambiar código por cada tenant nuevo, lo que bloquea la expansión planeada a otras islas. **La empresa no instrumenta la plataforma**: no mide latencia, disponibilidad ni tasa de errores, y los problemas se conocen por el Product Owner, por soporte o por reclamos. La empresa tiene en curso una reescritura en .NET 10 con migración a Microsoft Azure.

## 1.2 Objetivos de negocio
| ID | Objetivo de negocio | Evidencia | Atributo que induce |
|---|---|---|---|
| OB1 | Recuperar la confianza del usuario eliminando las caídas recurrentes, para que no vuelva al efectivo | ~6 caídas al día de 20–30 min, según el PO; la base de usuarios está disminuyendo | Disponibilidad |
| OB2 | Atender los picos de quincena, fin de mes y festividades sin perder transacciones (son los momentos de mayor ingreso por tarifas) | En los picos hay demasiada lentitud en las transferencias y recargas dentro de la app (reporte del PO) | Desempeño |
| OB3 | Expandirse a nuevas islas o marcas blancas sin cambiar código (*time to market*) | Hoy solo Curazao, con expansión planeada; "cada isla obliga a cambiar código" | Configurabilidad |
| OB4 | Mantener las licencias: KYC/AML y PCI DSS | Dominio regulado | Seguridad |
| OB5 | Cero dobles cobros y cero saldos descuadrados | Webhooks duplicados detectados por reclamos y en la conciliación, y posibles reintentos de usuarios tras operaciones lentas o interrumpidas (hipótesis: no se mide) | Requisito funcional del ledger (RF3), apoyado en Disponibilidad (reintentos seguros) |

## 1.3 Usuarios y stakeholders
| Stakeholder | Perfil | Interés principal |
|---|---|---|
| Personas (usuarios finales) | Residentes de Curazao que usan la app móvil para transferencias P2P, pagos QR, recargas, alcancías y solicitudes de pago | Pagar rápido y confiar en su saldo |
| Negocios y comercios | Negocios locales que cobran por QR y pagan una comisión por transacción | Cobrar por QR sin fallas y conciliar comisiones |
| Agentes | Puntos físicos que recargan saldo en efectivo o con tarjeta y cobran una comisión | Recargar en efectivo y cobrar su comisión |
| Operadores de back-office | Personal de Leeward Fintech Group en Curazao que usa el portal de administración | Revisar KYC, aprobar retiros y dar soporte (RBAC, auditoría) |
| Tenants (instituciones o marcas blancas por isla) | Institución o marca blanca que opera WallPay en una isla | Configurar tarifas, límites, contenido y moneda propios |
| Regulador | El banco central de Curazao y, después, el de cada isla nueva | Cumplimiento, trazabilidad y datos en jurisdicción |
| Dirección de Leeward Fintech Group | Dueña del producto y de la estrategia de expansión | Crecer a nuevas islas con costo controlado |
| Equipo de desarrollo y operaciones | Empresa de desarrollo que construye y opera la plataforma, con su ecosistema en Azure | Desplegar sin coordinar todos los servicios |

## 1.4 Requerimientos funcionales
El backlog tiene **22 épicas** y **~210 features/historias** (cifra redondeada), agrupadas en 15 módulos.

| # | Módulo | Resumen |
|---|---|---|
| RF1 | Identidad y seguridad | Login, MFA/OTP, PIN, biometría, gestión de dispositivos y sesiones, bloqueo de cuentas |
| RF2 | Registro, onboarding y KYC | Onboarding de personas, negocios, comercios y agentes; KYC con Shufti; revisión manual en back-office |
| RF3 | Billetera y ledger | Saldo, ledger de doble entrada (vía cuenta de compensación), montos bloqueados, límites, tarifas y comisiones configurables |
| RF4 | Recarga de saldo | Con tarjeta vía CyberSource (inmediata tras autorizarse, reembolsable); por transferencia bancaria manual (pendiente hasta aprobación de un admin); por agente en efectivo o tarjeta (inmediata, con comisión) |
| RF5 | Retiros | A cuenta bancaria (monto bloqueado hasta que un admin aprueba o rechaza); reembolso a la tarjeta de origen vía CyberSource (hasta el monto restante del depósito) |
| RF6 | Pagos | P2P con PIN u OTP; QR a comercios (con comisión del comercio y quién paga la tarifa configurable); solicitudes de pago individuales y grupales; pagos programados y recurrentes |
| RF7 | Contactos y grupos | Descubrimiento, favoritos, recientes, invitaciones, grupos para pagos |
| RF8 | Alcancías de ahorro | Subcuentas propias o compartidas, contribuciones de miembros, contribuciones programadas, retiro al wallet |
| RF9 | Notificaciones | Push, email, SMS (Twilio) e in-app por evento; plantillas por tenant; preferencias del usuario |
| RF10 | Back-office | Portal de administración: dashboards, gestión de clientes, colas de KYC, operaciones de billetera, permisos (RBAC), logs de auditoría, soporte |
| RF11 | Reportes y conciliación | Reportes operativos y financieros, exportes, conciliación, reportes de comisiones de comercios y agentes |
| RF12 | Configuración y multi-tenant | Alta de islas o marcas blancas; tarifas, límites, feature flags, modo mantenimiento, países y categorías de negocio |
| RF13 | Integraciones | Adaptadores y callbacks de CyberSource, Shufti, Twilio, email y webhooks |
| RF14 | Futuro | Cuentas de negocio multiusuario con flujos de aprobación, checkout unificado para comercios y billers, pay-through wallet |
| RF15 | Migración de datos | Migración del legacy (Laravel) a la nueva plataforma: mapeo, validación, conciliación y cutover |

**Tipos de transacción con tarifa configurable** (porcentual o fija, que se suman, con tope por comercio):

| Código | Transacción |
|---|---|
| PL | Recarga con tarjeta |
| WW | Wallet a wallet / QR |
| WD | Retiro o reembolso |
| MF | Recarga manual por banco |
| MC | Comisión de comercio |
| REQ | Solicitud de pago |
| DBT | Transferencia bancaria directa |
| SJ | Alcancía |

## 1.5 Restricciones
| ID | Restricción | Tipo |
|---|---|---|
| R1 | La plataforma se migra a la nube y debe ser **Microsoft Azure**: la empresa de desarrollo maneja todo su ecosistema (operación, CI/CD, monitoreo y licencias) en Azure | Técnica / organizacional |
| R1a | Los datos de pago y de KYC deben quedar en una región de Azure aceptada por el regulador de Curazao y, en la expansión, por el de cada isla nueva | Regulatoria |
| R2 | Stack definido por la empresa: .NET 10, SQL Server, React Router 8 | Técnica |
| R3 | Proveedores fijos: CyberSource (tarjetas, 3DS), Shufti (KYC), Twilio (SMS/OTP) | Técnica / contractual |
| R4 | Migración desde el legacy en Laravel con cutover controlado (RF15) | Proyecto |
| R5 | Hoy solo inglés, pero la plataforma debe permitir agregar idiomas paulatinamente sin cambiar código; moneda por tenant | Negocio |
| R6 | Conectividad variable en el Caribe (redes móviles y enlaces de agentes y comercios con latencia alta e intermitencias): la plataforma debe tolerar red degradada. Hipótesis a confirmar con medición | Entorno |
| R7 | SLA objetivo definido por la empresa de desarrollo: **99,95% de disponibilidad mensual** del flujo de pagos (máximo ~21,6 min de caída no planificada al mes) | Organizacional |

## 1.6 Estadísticas y métricas de uso
Datos reportados por el negocio. **La empresa no instrumenta la plataforma**: lo que no se mide se declara explícitamente, porque sin línea base no se puede verificar ninguna medida de respuesta.

| Métrica | Valor |
|---|---|
| Islas (tenants) activas | 1 (Curazao); expansión planeada a otras islas del Caribe |
| Tendencia de usuarios | En descenso |
| Caídas del servicio | ~6 caídas totales al día, de 20–30 min cada una (2–3 h diarias), cuando falla la BD o el nodo de cron (reporte del PO) |
| Lentitud diaria | Las transferencias y recargas tardan o se interrumpen a mitad de la operación todos los días (reporte del PO) |
| Lentitud en picos | Se agrava los días 15 y 30 (sobre todo al mediodía) y en festividades (diciembre, Carnaval) (reporte del PO) |
| Webhooks duplicados o perdidos | Se detectan por reclamos de doble cobro y en la conciliación (callbacks de CyberSource y Shufti) (reporte del PO) |
| Backlog | 22 épicas, ~210 features/historias |
| Tipos de transacción con tarifa | 8 (PL, WW, WD, MF, MC, REQ, DBT, SJ) |
| Rate limit del gateway | 100 solicitudes por minuto por IP |
| Vida del token de acceso | 1.440 min (24 h) |
| Caché de plantillas de notificación | 60 s por tenant |
| **No se mide** | Latencia, disponibilidad, tasa de errores, latencia percibida por el cliente (separada de la del servidor), operaciones interrumpidas o en estado incierto, reintentos del cliente, volumen de transacciones al mes, pagos recurrentes por batch |

---

# 2. Identificación de atributos de calidad

## 2.1 Criterio de selección
Se considera característica de arquitectura la que **(a)** especifica una consideración de diseño ajena al dominio, **(b)** influye en algún aspecto estructural del diseño y **(c)** es crítica para el éxito de la aplicación. La lista final se mantiene **lo más corta posible**, para no diseñar una arquitectura genérica que intente soportarlo todo.

## 2.2 De las preocupaciones del dominio a las características
| Preocupación del dominio (WallPay) | Objetivo | Características |
|---|---|---|
| Satisfacción y confianza del usuario ("puedo pagar cuando lo necesito") | OB1, OB5 | Disponibilidad, desempeño, tolerancia a fallas |
| Expansión a nuevas islas (*time to market*) | OB3 | Configurabilidad, extensibilidad, desplegabilidad |
| Picos de días de pago y festividades (ventaja competitiva frente al efectivo) | OB2 | Desempeño, escalabilidad, elasticidad |
| Cumplimiento regulatorio | OB4 | Seguridad, auditabilidad, legal |
| Saber si se cumple lo prometido (hoy no se mide nada) | OB1, OB2 | Observabilidad |

## 2.3 Características explícitas
Las que aparecen en los requerimientos, cada una amarrada a su fuente.

| Fuente (RF / restricción) | Característica | Categoría |
|---|---|---|
| RF1 (MFA/OTP, PIN, biometría, sesiones), RF2 (KYC) | Seguridad (*Security*), con autenticación y autorización | Transversal |
| RF10 (logs de auditoría), RF11 (conciliación) | Auditabilidad (*Auditability*) | Transversal (parte de seguridad) |
| RF3 (ledger de doble entrada, montos bloqueados), RF11 (conciliación) | Consistencia (*Consistency*) | Comportamental |
| RF12 (alta de islas, tarifas, límites, feature flags) | Configurabilidad (*Configurability*) por tenant | Estructural |
| RF9, RF12, R5 (idiomas paulatinos; moneda y plantillas por tenant) | Localización (*Localization*) | Estructural |
| RF13 (CyberSource, Shufti, Twilio, webhooks) | Interoperabilidad (*Interoperability*) | — |
| R1, R1a (migración a Azure, datos en una región aceptada) | *Zone-based availability* y *Region-based privacy and security* | Cloud |
| RF15 (migración del legacy y cutover) | Reemplazabilidad (*Replaceability*) | — |

> **Enfoque: disponibilidad, no consistencia.** Según el teorema CAP, ante una partición de red un sistema distribuido no puede garantizar a la vez
> disponibilidad y consistencia, y diseñar para maximizar ambas lleva a la arquitectura genérica que intenta soportarlo todo (el caso del *Vasa*).
> WallPay se enfoca en la **disponibilidad**, que es el síntoma que hoy aleja a los usuarios. La corrección del ledger (sin dobles cobros) sigue siendo un
> **requisito funcional** de RF3, pero no es uno de los atributos que dirigen la arquitectura.

## 2.4 Características implícitas
No aparecen en los requisitos, pero se deducen del dominio y de los síntomas.

| Característica | De dónde se deduce | Categoría |
|---|---|---|
| Disponibilidad (*Availability*) | Síntoma: ~6 caídas totales al día, de 20–30 min cada una, según el PO, que erosionan la confianza. No está en ningún requisito ni SLA, pero en una billetera se da por hecha | Operacional |
| Desempeño (*Performance*) | Síntoma: las transferencias y recargas tardan o se interrumpen a mitad de la operación todos los días, y peor en los picos (días de pago y festividades) (no se mide) | Operacional |
| Escalabilidad (*Scalability*) y elasticidad (*Elasticity*) | La demanda se concentra en picos periódicos; expansión planeada desde Curazao a otras islas | Operacional / Cloud |
| Tolerancia a fallas (*Fault Tolerance*) | Síntoma: caídas totales cuando falla la BD o el nodo de cron | Operacional |
| Recuperabilidad (*Recoverability*) | Hoy: un único datacenter y BD sin réplica. Con Azure: definir RTO/RPO por zona y por región | Operacional |
| Observabilidad (*Observability*) | La empresa no mide latencia, disponibilidad ni errores. Sin medición, ninguna medida de respuesta se puede verificar | Comportamental |
| Desplegabilidad (*Deployability*) | Despliegues coordinados entre servicios | Estructural |
| Factibilidad (*Feasibility*: costo y tiempo) | Restricción implícita de todo proyecto | — |

## 2.5 Hoja de trabajo y los 5 atributos más importantes
| # | Característica impulsora | Explícita / implícita | Objetivo | Por qué es crítica | Escenario |
|---|---|---|---|---|---|
| 1 | **Disponibilidad** | Implícita | OB1 | Hoy hay ~6 caídas al día de 20–30 min (2–3 h diarias), según el PO. Una billetera caída devuelve al usuario al efectivo y daña su confianza | E1 |
| 2 | **Desempeño** | Implícita | OB2 | La degradación coincide con el momento de mayor valor para el negocio | E2 |
| 3 | **Seguridad** | Explícita | OB4 | Dominio regulado: una brecha implica sanciones y la pérdida de la licencia | E3 |
| 4 | **Configurabilidad multi-tenant** | Explícita | OB3 | Cada isla nueva cuesta cambios de código y despliegues coordinados | — |
| 5 | **Observabilidad** | Implícita | OB1, OB2 | La empresa no mide latencia, disponibilidad ni errores: sin medición no se puede verificar el SLA ni ningún escenario | — |

**Otras consideradas (*others considered*):** consistencia (se descarta como atributo impulsor por el enfoque en disponibilidad; queda como requisito funcional del ledger), escalabilidad (cubierta en parte por desempeño), auditabilidad (se apoya en seguridad),
interoperabilidad, desplegabilidad, localización y usabilidad (el rediseño de UX y el design system no cumplen el criterio (b): no influyen en la estructura).

## 2.6 Trade-offs del top 5
Ninguna arquitectura maximiza todos los atributos: se busca la **menos mala** para este contexto.
- **Seguridad ↔ desempeño:** el step-up, el cifrado y la validación de tokens agregan latencia al flujo P2P.
- **Disponibilidad ↔ consistencia:** entre servicios se prefiere la disponibilidad y se acepta consistencia eventual (la configuración y las notificaciones llegan con retraso). El asiento del ledger se mantiene como transacción local.
- **Observabilidad ↔ costo y desempeño:** instrumentar todo agrega costo de ingesta y trabajo en cada servicio.
- **Configurabilidad ↔ desempeño / seguridad:** la base compartida por tenant es flexible, pero trae *noisy neighbor* y riesgo de fuga entre tenants.

---

# 3. Escenarios de atributos de calidad

Cada escenario tiene 6 partes: fuente, estímulo, artefacto, ambiente, respuesta y medida. Se presenta primero el **escenario general** del atributo, luego el **escenario concreto** en una frase y, por último, la tabla. La respuesta describe **qué hace el sistema**; el **cómo** son las tácticas de la sección 4.

## 3.1 Priorización: mini árbol de utilidad
Cada hoja lleva (valor de negocio, riesgo técnico) en escala H/M/L. Se desarrollan tres escenarios: E1, E2 y E3.

| Atributo | Refinamiento | Escenario | (Negocio, Riesgo) |
|---|---|---|---|
| Disponibilidad | Falla de la BD del ledger | E1 | (H, H) |
| Desempeño | Contención en la carga pico (días de pago y festividades) | E2 | (H, M): el volumen es bajo (~900 usuarios), así que el riesgo técnico es medio |
| Seguridad | Toma de cuenta (*account takeover*) | E3 | (H, M) |
| Configurabilidad | Alta de una isla nueva | — (fuera de los 3 escenarios) | (H, M) |
| Observabilidad | Medir disponibilidad, latencia y errores | — (fuera de los 3 escenarios) | (H, L) |

## E1 · Disponibilidad
**Escenario general:** fuente *interna: hardware/software* · estímulo *falla: caída (crash)* · ambiente *operación normal / pico* · respuesta *detectar la falla y recuperarse sin que se convierta en fallo* · medida *tiempo de detección, tiempo de recuperación, % de disponibilidad*.

**Escenario concreto:** _En la hora pico de un día de pago, el nodo primario de la base de datos del ledger se cae. El sistema detecta la falla, promueve una réplica y continúa procesando pagos: detecta en ≤ 10 s, se recupera en ≤ 60 s, no pierde transacciones confirmadas y no duplica cobros._

| Parte | Detalle |
|---|---|
| Fuente | Interna: falla de hardware o software en el servidor de base de datos |
| Estímulo | Caída (*crash*): el nodo primario de la BD del ledger deja de responder |
| Artefacto | Almacenamiento: BD del ledger del servicio de Transacciones |
| Ambiente | Operación normal, en la hora pico de un día de pago (día 15 o 30, al mediodía) |
| Respuesta | Detecta la falla, enmascara la caída frente al usuario (las solicitudes en curso se reintentan), continúa operando sobre la réplica e informa al operador |
| Medida | **Disponibilidad ≥ 99,95% mensual** (SLA, ≤ 21,6 min de caída no planificada al mes) · detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 para transacciones confirmadas · 0 cobros duplicados · ≤ 0,5% de solicitudes fallidas durante el failover |

> **SLA:** la empresa de desarrollo define como aceptable un **99,95% de disponibilidad mensual** del flujo de pagos (R7). Se calcula sobre caídas no planificadas: las ventanas de mantenimiento programado no cuentan. Equivale a ~21,6 min al mes, frente a las 60–90 h que hoy se estiman a partir del reporte del PO (~88–92%).

## E2 · Desempeño
**Escenario general:** fuente *externa: solicitudes de usuarios* · estímulo *llegada periódica de eventos* · ambiente *carga pico* · respuesta *el sistema retorna una respuesta y atiende primero el evento de mayor prioridad* · medida *latencia (p95/p99), throughput, % de solicitudes no atendidas*.

**Escenario concreto:** _Al mediodía de una quincena, los usuarios de Curazao envían una ráfaga de ~150 transferencias, pagos QR y recargas en 5 min, mientras corre el batch de pagos recurrentes. El sistema atiende todas las solicitudes con p95 ≤ 1,5 s y p99 ≤ 3 s, sin caerse y sin perder ninguna transacción, y difiere el trabajo no crítico._

| Parte | Detalle |
|---|---|
| Fuente | Externa: usuarios móviles autenticados de Curazao (personas y comercios) |
| Estímulo | Llegada periódica de una ráfaga de **~150 transferencias P2P, pagos QR y recargas en 5 min** |
| Artefacto | Flujo de pago: API Gateway → servicio de Transacciones → ledger |
| Ambiente | Carga pico (ventana conocida: día 15 o 30 al mediodía, o festividades como diciembre y Carnaval), con el batch de recurrentes ejecutándose sobre la misma BD |
| Respuesta | Autoriza o rechaza cada pago y le da prioridad frente a las tareas diferibles (notificaciones, reportes, recurrentes) |
| Medida | p95 ≤ 1,5 s y p99 ≤ 3 s en transferencias y recargas · el 100% de las ~150 solicitudes atendidas · 0 solicitudes fallidas o perdidas · 0 caídas del servicio durante la ventana · el trabajo diferido termina en ≤ 15 min |

> **Por qué una carga tan baja:** el volumen no explica la lentitud. La causa es la **contención**: llamadas síncronas en cadena y el batch de recurrentes compitiendo con los pagos por la misma BD. Por eso las tácticas de la sección 4 son de **gestión de recursos y prioridad**, no de escalado. No hay una línea base medida: el valor se valida al instrumentar la plataforma.

## E3 · Seguridad
**Escenario general:** fuente *humano, externo, no identificado* · estímulo *intento no autorizado de acceder a servicios del sistema y de cambiar datos* · artefacto *servicios del sistema y datos* · ambiente *en línea, totalmente operativo* · respuesta *proteger de acceso no autorizado, identificar a las partes con certeza, registrar y notificar* · medida *exactitud de detección, tiempo hasta detectar, cuánto del recurso se compromete*.

**Escenario concreto:** _Un atacante externo, con credenciales obtenidas por phishing o SIM swap, lanza de noche intentos automatizados de inicio de sesión y de
transferencia desde dispositivos nuevos, a razón de hasta 1.000 solicitudes por minuto (RPM) repartidas en 10 direcciones IP, para vaciar cuentas hacia un beneficiario
desconocido. El sistema detecta el ataque en < 2 s, exige verificación adicional, retiene las transferencias, notifica al titular y sigue atendiendo a los usuarios legítimos:
0 fondos transferidos sin verificación._

| Parte | Detalle |
|---|---|
| Fuente | Humano externo no identificado, con credenciales válidas robadas (phishing o SIM swap) y herramientas de automatización |
| Estímulo | Intentos no autorizados de acceso y de transferencia del saldo completo a un beneficiario nuevo, hasta **1.000 RPM** desde 10 IP |
| Artefacto | API Gateway, servicio de Identidad y servicio de Transacciones (pagos P2P) |
| Ambiente | En línea y totalmente operativo, en horario nocturno (00:00–05:00) |
| Respuesta | Detecta el patrón de ataque, identifica a la parte con certeza (segundo factor que no es SMS), retiene la transferencia, restringe el acceso, notifica al titular y registra cada intento |
| Medida | Detección en < 2 s · ≤ 100 RPM admitidas por IP y ≤ 5 intentos fallidos por cuenta en 1 min antes de restringirla · 100% de las transferencias desde dispositivos nuevos con verificación adicional · 0 fondos transferidos sin verificación · notificación en < 30 s · 100% de los intentos registrados de forma inmutable · los pagos legítimos mantienen p95 ≤ 1,5 s durante el ataque |

### Dimensionamiento con RPM y ley de Little
La ley de Little relaciona las solicitudes simultáneas en el sistema (**L**) con la tasa de llegada (**λ**) y el tiempo que cada una permanece en él (**W**): **L = λ × W**.

| Carga | λ | W | L = λ × W |
|---|---|---|---|
| Pagos legítimos en el pico (E2: ~150 solicitudes en 5 min) | 30 RPM = 0,5 solicitudes/s | 1,5 s (p95) | ≈ 0,75 simultáneas |
| Ataque admitido en el peor caso (10 IP × 100 RPM) | 1.000 RPM ≈ 16,7 solicitudes/s | 2 s (límite de detección) | ≈ 33 simultáneas |

El ataque multiplica por ~33 la tasa de llegada y por ~44 la concurrencia. Por eso la evaluación de riesgo debe sostener **al menos 35 evaluaciones simultáneas** sin degradar los pagos legítimos,
y el límite por IP no basta: un ataque distribuido en más IP crece de forma lineal, así que se necesita además la restricción **por cuenta**. Los valores de W son cotas (p95 y límite de detección), no promedios medidos, por lo que L queda estimada por lo alto.

---

# 4. Tácticas y patrones

Cada escenario se cumple con pocas tácticas, nombradas según el árbol de su atributo. Para cada una se explica **qué hace**, **cómo se usa en WallPay** y **qué parte de la medida cubre**. Solo se incluyen las que responden a E1, E2 o E3.

## 4.1 E1 · Disponibilidad (falla de la BD del ledger)
La cadena a lograr es: detectar la falla (≤ 10 s), recuperarse (≤ 60 s) sin perder ni duplicar transacciones y evitar que se repita, dentro del SLA de 99,95%.

### Tácticas
| Táctica (rama) | Qué hace | Cómo se usa en WallPay | Medida que cubre |
|---|---|---|---|
| **Monitor** (detectar fallas) | Un componente vigila la salud de los demás | Azure Monitor y los sondeos de la plataforma vigilan la BD, las réplicas de los servicios y las colas, y avisan al operador | Detección ≤ 10 s |
| **Heartbeat** (detectar fallas) | El componente vigilado envía una señal periódica; si falta, se asume la falla | La BD primaria y las réplicas de cómputo reportan su salud cada pocos segundos | Detección ≤ 10 s |
| **Redundant Spare** (recuperarse) | Un duplicado toma el trabajo cuando falla el principal | Réplica síncrona del ledger en otra zona, con failover automático; dos o más réplicas de cada servicio | RTO ≤ 60 s, RPO = 0 |
| **Retry** (recuperarse) | Reintenta una operación ante una falla transitoria, con un límite | Las solicitudes en curso durante el failover se reintentan con backoff y la misma Idempotency-Key | ≤ 0,5% fallidas, 0 cobros duplicados |
| **Graceful Degradation** (recuperarse) | Mantiene las funciones críticas y sacrifica las demás | Si falla CyberSource solo se suspenden las recargas con tarjeta; notificaciones y reportes pueden esperar y los pagos siguen | SLA de 99,95% del flujo de pagos |
| **Removal from Service** (prevenir fallas) | Saca un componente de servicio antes de que cause un fallo | La réplica que no responde a los sondeos sale del balanceo y se reinicia | SLA, ≤ 0,5% fallidas |
| **Transactions** (prevenir fallas) | Agrupa cambios con propiedades ACID | El asiento del ledger y el evento a publicar se confirman juntos en una transacción local | 0 transacciones perdidas o a medias |

### Patrones
- **Redundant Spare en caliente (*hot spare*):** la réplica secundaria mantiene el mismo estado que la primaria y puede relevarla en segundos. Se prefiere a un repuesto tibio o frío porque su tiempo de recuperación no cabe en el SLA. **Costo:** es la alternativa más cara.
- **Circuit Breaker:** tras varios fallos seguidos hacia CyberSource, Shufti o Twilio, las llamadas fallan de inmediato durante un tiempo y luego se prueba de nuevo. Evita que un proveedor lento consuma los recursos de los pagos. **Costo:** hay que calibrar umbrales.
- **Transactional Outbox e Idempotency Key:** hacen seguros la táctica Transactions y los reintentos: ningún evento se pierde y repetir una solicitud no repite el cobro.

## 4.2 E2 · Desempeño (contención en la carga pico)
El problema no es el volumen (30 RPM) sino que el batch y las notificaciones compiten con los pagos. Por eso se controla la demanda y se administran los recursos, antes que añadir capacidad.

### Tácticas
| Táctica (rama) | Qué hace | Cómo se usa en WallPay | Medida que cubre |
|---|---|---|---|
| **Manage Work Requests** (controlar la demanda) | Acuerda y limita la tasa de llegada que el sistema admite | El Gateway admite hasta 100 RPM por IP; por encima, la respuesta no se garantiza | p95 y p99 estables |
| **Limit Event Response** (controlar la demanda) | Procesa los eventos hasta una tasa máxima; el resto espera | El Worker procesa los recurrentes a un ritmo máximo, no tan rápido como puede | p95 ≤ 1,5 s con el batch activo |
| **Prioritize Events** (controlar la demanda) | Atiende primero lo más importante | Primero pagos y recargas en línea; después recurrentes, notificaciones y reportes | p95/p99; diferido en ≤ 15 min |
| **Maintain Multiple Copies of Computations** (gestionar recursos) | Réplicas de un servicio reparten las solicitudes | Dos o más réplicas del servicio de Transacciones | p95/p99, 100% atendidas |
| **Maintain Multiple Copies of Data** (gestionar recursos) | Copias de datos reducen la contención | Reportes sobre la réplica legible; tarifas y límites en caché local | Pagos sin competir con reportes |
| **Schedule Resources** (gestionar recursos) | Define quién usa un recurso en disputa y cuándo | Lotes pequeños con concurrencia limitada sobre la BD, que ceden ante los pagos (prioridad fija) | p95/p99 |
| **Bound Queue Sizes** (gestionar recursos) | Limita lo que puede acumularse en cola | La cola en memoria del Worker es acotada; lo que no cabe sigue pendiente en la BD, no se descarta | 0 solicitudes perdidas, 0 caídas |

No se usa **Increase Resources** como respuesta principal: agrandar la base cuesta más y no elimina la contención.

### Patrones
- **Throttling:** un regulador en el Gateway controla el ritmo de entrada y protege a los servicios de la sobrecarga. **Costo:** si el límite está mal puesto rechaza tráfico legítimo (varios agentes detrás de una misma IP).
- **Load Balancer:** reparte las solicitudes entre las réplicas y hace invisible la caída de una. **Costo:** debe estar replicado para no ser un punto único de falla.
- **Worker con Competing Consumers:** el trabajo diferido sale de la API y varias instancias lo consumen sin bloquear el pago. **Costo:** esas tareas pueden tardar más en el pico.

## 4.3 E3 · Seguridad (toma de cuenta con ataques automatizados)
Se debe detectar el ataque (< 2 s), impedir que salga dinero, reaccionar y dejar evidencia, sin afectar a los usuarios legítimos.

### Tácticas
| Táctica (rama) | Qué hace | Cómo se usa en WallPay | Medida que cubre |
|---|---|---|---|
| **Detect Intrusion** (detectar ataques) | Compara el patrón de solicitudes con comportamientos maliciosos conocidos | Reglas sobre dispositivo nuevo, beneficiario nuevo, monto, hora y velocidad de intentos | Detección < 2 s |
| **Detect Service Denial** (detectar ataques) | Compara el tráfico entrante con perfiles de denegación de servicio | Alerta cuando las RPM por IP o totales superan el perfil normal (pico legítimo: ~30 RPM) | Pagos legítimos con p95 ≤ 1,5 s |
| **Identify Actors** (resistir) | Identifica el origen de cada entrada | Usuario, dispositivo vinculado e IP en cada solicitud | 100% de dispositivos nuevos reconocidos |
| **Authenticate Actors** (resistir) | Comprueba que el actor es quien dice ser | Step-up con un segundo factor ligado al dispositivo, no por SMS (inútil ante SIM swap) | 0 fondos sin verificación |
| **Limit Access** (resistir) | Reduce los puntos de entrada y el tráfico que pasa | Solo el Gateway es público y aplica 100 RPM por IP | ≤ 100 RPM por IP |
| **Restrict Login** (reaccionar) | Limita el acceso tras intentos fallidos repetidos | Tras 5 intentos fallidos en 1 min se restringe la cuenta, con bloqueo creciente | ≤ 5 intentos por cuenta |
| **Revoke Access** (reaccionar) | Restringe recursos sensibles ante un ataque | Retiene la transferencia y revoca las sesiones; los JWT duran 15 min | 0 fondos sin verificación |
| **Inform Actors** (reaccionar) | Avisa a quienes deben actuar | Notificación al titular y alerta a back-office | Notificación < 30 s |
| **Audit** (recuperarse) | Guarda las acciones y sus efectos para rastrear al atacante | Registro append-only de cada intento | 100% registrados |
| **Nonrepudiation** (recuperarse) | Impide negar que se envió una orden | El token de step-up va firmado y ligado a la operación | Evidencia de quién autorizó |

### Patrones
- **Security Gateway:** el API Gateway centraliza TLS, validación de entrada, validación del token, límites y registro, y es lo único expuesto. **Costo:** puede ser un punto único de falla (se replica, ver E1) y agrega latencia.
- **Step-up authentication con device binding:** solo las operaciones de riesgo piden el segundo factor, así el usuario habitual no sufre fricción. **Costo:** falsos positivos y una recuperación de cuenta más compleja.

## 4.4 Tácticas que se cruzan entre escenarios
- El **límite por IP** sirve a E2 (controla la demanda) y a E3 (frena el ataque).
- Las **réplicas** sirven a E1 (redundancia) y a E2 (reparto de carga).
- El **step-up** y la detección agregan latencia: E3 se paga en parte con el presupuesto de E2.

---

# 5. Diseño de arquitectura

Diseño con **ADD (Attribute-Driven Design)**. Los servicios de Azure son una propuesta del equipo.

## 5.1 Propósito del diseño y alcance
- **Propósito:** definir la arquitectura **TO-BE recomendada** de WallPay para operar en Curazao con disponibilidad y desempeño estables en los picos, cumpliendo el SLA de 99,95%, y listo para sumar islas sin cambiar código.
- **Tipo de diseño:** *brownfield*. Parte de la plataforma actual (Laravel on-premise) y de la reescritura en curso (.NET 10, tres servicios, Azure). El diseño conserva lo que sirve de esa reescritura (los tres servicios de dominio, SQL Server, React Router 8) y cambia lo que impide cumplir los escenarios: la comunicación síncrona entre servicios, el trabajo diferido sobre la misma base que los pagos y las notificaciones dentro de la transacción.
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
**Arquitectura basada en servicios**: pocos servicios de dominio, de grano grueso, detrás de un API Gateway, más **mensajería asíncrona de tipo broker** solo para integrar y notificar. Lo habitual en este estilo es una base compartida; aquí se usa la variante de **una base por dominio**, para que una base no sea el punto de falla ni de contención de todos. La elección compara nueve estilos (capas, monolito modular, microkernel, tuberías y filtros, basada en servicios, SOA, microservicios, basada en eventos y basada en espacio) contra cinco criterios derivados de los drivers; el análisis completo y los motivos de cada descarte están en el **ADR-001**. Aquí se resume la comparación con las tres alternativas más cercanas.

| Se evalúa | Monolito modular | **Basada en servicios (elegido)** | Microservicios |
|---|---|---|---|
| Aislar la caída de Notificaciones, jobs e Identidad de los pagos (D1, D2) | ✗ un solo proceso | ✓ | ✓ |
| Transacción local del pago en el ledger (RF3) | ✓ | ✓ dentro del servicio | ✗ exige sagas |
| Costo y complejidad operativa con ~900 usuarios | el menor | moderado | ✗ el mayor |
| Coherencia con la reescritura en curso (3 servicios) | ✗ rehace el rumbo | ✓ | ✗ la parte más fina |

## 5.4 Iteraciones ADD
Cada iteración sigue los pasos de ADD: objetivo, elementos que se refinan, conceptos de diseño, instanciación, bocetos y decisiones, y análisis.

### Iteración 0 · Estructura general (todos los drivers, restricciones R1–R3)
- **Objetivo:** definir la estructura general: cuántas unidades desplegables hay, qué datos tiene cada una y cómo se comunican.
- **Elemento refinado:** el sistema completo.
- **Conceptos:** estilo basado en servicios; **API Gateway**; **base de datos por servicio**; mensajería broker; componentes gestionados de Azure (Container Apps, SQL Database, Service Bus).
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

> Los servicios de Azure, el estilo basado en servicios y la seguridad a nivel de fila no son tácticas: son la instanciación elegida.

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
**Servicio de Transacciones (API)**

![Transacciones](../diagramas/png/03-componentes-transacciones.png)

**Worker de Transacciones**

![Worker](../diagramas/png/04-componentes-worker.png)

**Servicio de Identidad**

![Identidad](../diagramas/png/05-componentes-identidad.png)

**Servicio de Clientes y Tenants**

![Clientes](../diagramas/png/06-componentes-clientes.png)

**Servicio de Notificaciones**

![Notificaciones](../diagramas/png/07-componentes-notificaciones.png)

## 5.7 Trazabilidad del diseño
| Driver | Elementos que lo cumplen | ADR | Riesgos |
|---|---|---|---|
| D1 Disponibilidad | BD del Ledger zona redundante, ≥ 2 réplicas en zonas distintas, Circuit Breaker, Idempotency Filter, Webhook Inbox, Outbox, región DR | 002, 003, 004, 008 | R-01, R-02, R-03, R-07, R-11 |
| D2 Desempeño | Worker separado, bus, réplica legible, caché de configuración, rate limiting | 003, 005 | R-04, R-08 |
| D3 Seguridad | Gateway con límites, Account Protection, Step-up, Device Registry, auditoría append-only | 006 | R-05, R-06, R-13 |
| D4 Configurabilidad | Tenant Configuration Module, caché por evento, RLS | 007 | R-10 |
| D5 Observabilidad | OpenTelemetry en todos los contenedores, paneles y alertas | 009 | R-08 |

## 5.8 Análisis del diseño
- **Cubierto:** E1 ante falla de nodo o zona; E2 por eliminación de la contención; E3 con límites, detección y step-up; D4 y D5 por diseño.
- **Abierto (pasa a la sección 7):** DR entre regiones, región aceptada por el regulador, tier del bus, medición, migración de saldos del legacy y capacidad del equipo.
- **Por verificar:** un ejercicio de failover y una prueba de carga que confirmen E1 y E2.

---

# 6. Decisiones de arquitectura (ADR)

Nueve decisiones tomadas en el diseño de la sección 5, todas en estado **Propuesto**. Cada ADR usa: título, estado, contexto (con alternativas), decisión, consecuencias, cumplimiento y notas.

| ADR | Decisión | Driver | Iteración |
|---|---|---|---|
| 001 | Estilo: arquitectura basada en servicios con cuatro servicios de dominio y un broker de mensajes | Todos | 0 |
| 002 | Azure SQL Business Critical, zona redundante, para el ledger | D1 | 1 |
| 003 | Mensajería asíncrona con Azure Service Bus, outbox e inbox | D1, D2 | 1, 2 |
| 004 | Idempotencia y ledger de doble entrada append-only | D1 | 1 |
| 005 | Trabajo diferido en un Worker a baja prioridad | D2 | 2 |
| 006 | Step-up con un segundo factor que no es SMS, límites de intentos y tokens de corta vida | D3 | 3 |
| 007 | Multi-tenancy en base compartida, con seguridad a nivel de fila y configuración por evento | D4 | 4 |
| 008 | Azure Container Apps con al menos dos réplicas en zonas distintas | D1 | 0, 1 |
| 009 | Observabilidad con OpenTelemetry y Azure Monitor desde el primer día | D5 | 5 |

---

## ADR-001. Arquitectura basada en servicios con cuatro servicios de dominio y un broker de mensajes
**Estado:** Propuesto

**Contexto.** La plataforma actual es un monolito distribuido: llamadas HTTP síncronas, despliegues coordinados y una base sin réplica. La empresa ya reescribe en .NET 10 con tres servicios (Onboarding/Clientes, Identidad y Transacciones). Hay ~900 usuarios, una base que desciende y una plataforma que hoy no se mide. El estilo es la decisión que condiciona todas las demás: define cómo se aíslan las fallas (D1), dónde compiten los pagos por recursos (D2), si el pago puede ser una transacción local (RF3) y cuánto cuesta sumar una isla (D4) y operar el sistema.

**Criterios de decisión.** Salen de los drivers de la sección 5:

| Criterio | Driver | Qué se exige |
|---|---|---|
| C1 Tolerancia a fallos | D1 | Que la caída de un componente (notificaciones, jobs, identidad) no tumbe los pagos: mínimo 3 de 5 |
| C2 Capacidad de respuesta | D2 | Que los pagos no se serialicen detrás de trabajo diferido ni de cadenas síncronas largas |
| C3 Transacción local | RF3, D1 | Que el pago sea una transacción ACID local, sin sagas entre servicios |
| C4 Desplegabilidad y evolutividad | D4 | Desplegar y evolucionar partes por separado; sumar una isla sin tocar el resto |
| C5 Costo y simplicidad | Preocupaciones | Costo máximo moderado ($$): la base de usuarios baja y la empresa no tiene observabilidad |

La escalabilidad y la elasticidad extremas **no** son un criterio: el pico de E2 es de ~150 solicitudes en 5 min.

**Cuantos de arquitectura.** En el backend, las partes del sistema necesitan características distintas:

| Cuanto | Incluye | Características dominantes |
|---|---|---|
| Transacciones | API, Worker y BD del Ledger (comparten la base) | Disponibilidad, desempeño y corrección del ledger |
| Identidad | Servicio y su base | Seguridad |
| Clientes y Tenants | Servicio y su base | Configurabilidad |
| Notificaciones | Servicio y su base | Tolera retraso; su falla debe quedar aislada |

Con más de un conjunto de características, un solo cuanto (monolito) no basta y se justifica distribuir. La integración por el bus es asíncrona y el pago no llama a otros servicios, así que los cuantos no quedan acoplados en ejecución.

**Alternativas consideradas.** Calificación de cada estilo de 1 a 5 en las características que importan aquí:

| Estilo | Costo | Simplicidad | Tolerancia a fallos | Respuesta | Desplegabilidad | Evolutividad | Veredicto |
|---|---|---|---|---|---|---|---|
| Capas | $ | 5 | 1 | 3 | 1 | 1 | ✗ C1 y C4 |
| Monolito modular | $ | 5 | 1 | 3 | 2 | 2 | ✗ C1 |
| Microkernel | $ | 4 | 1 | 3 | 3 | 3 | ✗ C1 |
| Tuberías y filtros | $ | 4 | 1 | 3 | 2 | 3 | ✗ no encaja con un flujo interactivo |
| **Basada en servicios** | **$$** | **3** | **3** | **3** | **4** | **4** | ✓ cumple C1 a C5 |
| SOA | $$$$ | 1 | 3 | 2 | 1 | 1 | ✗ C5 |
| Microservicios | $$$$$ | 1 | 5 | 2 | 5 | 5 | ✗ C3 y C5 |
| Basada en eventos (EDA) | $$$ | 2 | 5 | 5 | 3 | 5 | ✗ como estilo único: C3 y C5 |
| Basada en espacio | $$$$$ | 1 | 3 | 5 | 3 | 3 | ✗ C5 |

Por qué se descarta cada uno:
1. **Capas, monolito modular y microkernel:** son monolíticos, con una sola unidad de despliegue y tolerancia a fallos de 1 sobre 5: la caída de cualquier parte (un job, un canal de notificación) tumba todo, que es el problema que hay que resolver (D1). El monolito modular es el más barato y es el plan de contingencia si el equipo no puede operar varios servicios. El microkernel resuelve la variación por cliente con plugins, pero la variación por isla en WallPay son parámetros (tarifas, límites, moneda, idiomas), no código distinto; se resuelve con datos (ADR-007).
2. **Tuberías y filtros:** es para procesamiento unidireccional por etapas; un pago es una interacción con respuesta inmediata.
3. **SOA:** parte la plataforma por capas técnicas, con un bus central y servicios reutilizables que acoplan los despliegues. Cuesta bastante más que la basada en servicios ($$$$ frente a $$) y repetiría el acoplamiento que hoy duele.
4. **Microservicios:** es el estilo con mejores calificaciones de ingeniería, pero tiene el costo más alto, una respuesta baja (2) por la red y la seguridad en cada endpoint, y exige que cada servicio tenga su base. Partir Ledger y Payments obligaría a sagas para cada pago, y necesitar una saga señala una frontera mal trazada. Además exige observabilidad, plataforma y pruebas de contrato que hoy no existen: la empresa no mide la plataforma. Con ~900 usuarios, su ventaja (escalar por partes) no responde a ningún escenario.
5. **Basada en eventos como estilo único:** da la mejor respuesta y tolerancia a fallos, pero los flujos no son deterministas, son difíciles de probar y dejan el saldo con consistencia eventual, inaceptable para el ledger (RF3).
6. **Basada en espacio:** está pensada para picos extremos de concurrencia, con datos replicados en memoria. El pico de E2 es de ~150 solicitudes en 5 min, y es de los estilos más caros y complejos.
7. **Basada en servicios:** pocos servicios de dominio de grano grueso, con ACID local. Es el estilo distribuido más barato y simple, y la única opción que pasa todos los criterios.

**Decisión.** Usaremos una **arquitectura basada en servicios**, con cuatro servicios de dominio (Identidad, Clientes y Tenants, Transacciones y Notificaciones), una base por servicio y un API Gateway delante. Lo habitual en este estilo es una base compartida; se elige la variante de una base por dominio porque la compartida sería un punto de falla común (D1), pondría a competir las cargas (D2) y reduciría el sistema a un solo cuanto. El precio es operar más bases y sincronizar datos por eventos. Los servicios se integran con un **broker de mensajes** (el estilo basado en eventos, solo en su variante de broker y solo donde da valor: integración entre servicios y notificaciones; ADR-003). Las partes críticas siguen un estilo síncrono y transaccional: el Servicio de Transacciones conserva ledger, tarifas, pagos y alcancías juntos para que el pago sea una **transacción local**.

La justificación de negocio es el costo y el tiempo: es el estilo que cumple la disponibilidad (D1) y el desempeño (D2) que recuperan la confianza del usuario con el costo más bajo, y reaprovecha los tres servicios que la empresa ya construye. La justificación técnica es que aísla fallas y cargas distintas sin pagar la complejidad de los microservicios y conservando la transacción local del pago.

**Consecuencias.**
- (+) Una caída de Notificaciones o de Identidad no tumba la ruta de pagos. Costo y operación moderados.
- (+) Camino evolutivo: monolito modular → servicios → microservicios selectivos. Un servicio se parte después, con evidencia.
- (−) Los servicios gruesos escalan en bloque. Cuatro servicios exigen contratos y pruebas de contrato.
- (−) Si el Servicio de Transacciones crece sin control, puede volverse un nuevo monolito: hay que vigilar su tamaño.
- (−) El estilo es híbrido (servicios y broker), con más piezas que un monolito.

**Cumplimiento.** Prueba de arquitectura en el pipeline (dependencias entre proyectos) que prohíba que un servicio lea la base de otro; revisión de diseño ante cualquier servicio nuevo.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30. Aprobación: pendiente. Se revisa si un servicio necesita escalar o desplegar de forma independiente por evidencia medida (por ejemplo, otro SLA, otra escala o aislamiento regulatorio) y se evalúa extraerlo.

---

## ADR-002. Azure SQL Business Critical, zona redundante, para el ledger
**Estado:** Propuesto

**Contexto.** E1 exige detectar la falla de la base del ledger en ≤ 10 s, recuperarse en ≤ 60 s y no perder transacciones confirmadas (RPO = 0), dentro de un SLA de 99,95% mensual. Hoy la base no tiene réplica ni failover. La restricción R2 fija SQL Server. Alternativas:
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

**Contexto.** Los webhooks de CyberSource y Shufti llegan perdidos o duplicados y producen reclamos de doble cobro y saldos descuadrados (OB5). Para cumplir E1 las solicitudes en curso durante un failover deben reintentarse, y la app también reintenta cuando la red móvil se corta: sin protección, reintentar duplica el cobro. Alternativas:
1. **Bloqueos o transacciones distribuidas** entre servicios: caras y frágiles.
2. **Saga con compensaciones:** necesaria solo si el pago cruza servicios, lo que ADR-001 evita.
3. **Idempotencia + inbox + ledger inmutable** dentro del servicio, con transacción local.

**Decisión.** Exigiremos una **Idempotency-Key** en toda operación que mueva dinero, registraremos cada webhook en un **inbox** deduplicado por el id del evento y aplicaremos su efecto en la **misma transacción local**. El ledger será de **doble entrada y append-only**: las correcciones son asientos nuevos, nunca actualizaciones. Toda solicitud repetida con la misma clave devolverá el resultado de la primera ejecución, y el servicio expondrá la **consulta del estado de la operación** por esa clave (confirmada, pendiente o fallida). La app reutilizará la clave en cada reintento y consultará el estado antes de pedirle al usuario que repita. Las claves se conservan al menos 24 h. Es la forma más simple de garantizar que el duplicado no produzca efecto, que el usuario sepa en qué quedó su operación y de conservar la trazabilidad que pide el regulador.

**Consecuencias.**
- (+) 0 dobles cobros por duplicado o por reintento del cliente; el usuario conoce el estado de su operación; trazabilidad completa y conciliación sencilla.
- (−) Tabla de claves e inbox que crecen: requieren retención y depuración.
- (−) El webhook fuera de orden necesita una máquina de estados del pago.
- (−) Los clientes (la app) deben generar y reusar la clave.

**Cumplimiento.** Prueba de propiedad en el pipeline: N entregas del mismo webhook producen un solo asiento; prueba de que ningún proceso hace UPDATE o DELETE sobre la tabla de asientos; prueba de reintento tras un corte de conexión simulado, que debe producir un solo asiento y devolver el mismo resultado; conciliación diaria con el reporte del proveedor.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30.

---

## ADR-005. Trabajo diferido en un Worker a baja prioridad
**Estado:** Propuesto

**Contexto.** Los pagos recurrentes y programados, las contribuciones y los reportes corren como cron en un único nodo y compiten con los pagos por la misma base. Con ~900 usuarios, la lentitud en los picos viene de la **contención**, no del volumen (E2). Alternativas:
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

## ADR-006. Step-up con un segundo factor que no es SMS, límites de intentos y tokens de corta vida
**Estado:** Propuesto

**Contexto.** E3: un atacante con credenciales robadas (phishing o SIM swap) intenta vaciar cuentas desde dispositivos nuevos, con hasta 1.000 RPM repartidas en 10 IP. Hoy los tokens duran 24 h, una ventana amplia. El SMS no sirve como segundo factor ante un SIM swap. Alternativas:
1. **OTP por SMS** como único refuerzo: vulnerable a SIM swap.
2. **Token de 24 h** sin refuerzo: ventana de ataque amplia.
3. **Step-up con segundo factor ligado al dispositivo** (biometría o aprobación en un dispositivo vinculado), **JWT de 15 min** y refresh rotable.

**Decisión.** Usaremos **step-up authentication** con un segundo factor **que no es SMS**, ligado a un dispositivo registrado, para toda operación de riesgo (dispositivo nuevo, beneficiario nuevo o monto alto). Identidad emite un *step-up token* firmado y ligado a la operación; el Servicio de Transacciones lo valida **sin llamar a Identidad** y decide el riesgo con datos locales. Los JWT durarán 15 min con refresh rotable. El Gateway admitirá hasta 100 RPM por IP e Identidad restringirá la cuenta tras 5 intentos fallidos en 1 min, porque el límite por IP no frena un ataque distribuido. Es la forma de cumplir E3 sin crear una dependencia síncrona en el camino del pago.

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

**Contexto.** R1 fija Azure. En el estado actual un solo nodo de cron y una sola instancia por servicio son puntos únicos de falla; migrarlos tal cual (*lift-and-shift*) paga la nube sin ganar disponibilidad. Alternativas:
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

**Contexto.** La empresa no mide latencia, disponibilidad ni errores; los problemas se conocen por el Product Owner y por reclamos. Sin medición, ni el SLA de 99,95% ni las medidas de los escenarios (≤ 10 s, ≤ 60 s, p95 ≤ 1,5 s) se pueden verificar, y una arquitectura distribuida sin trazas es más difícil de depurar. Alternativas:
1. **Seguir sin instrumentar:** E1 y E2 quedan sin verificar.
2. **Herramienta propietaria de un proveedor** por servicio: acopla el código al proveedor.
3. **OpenTelemetry** en todos los servicios, con exportación a Azure Monitor / Application Insights.

**Decisión.** Instrumentaremos todos los servicios con **OpenTelemetry** (trazas, métricas y logs con un id de correlación) y los exportaremos a **Azure Monitor / Application Insights**. Definiremos paneles y alertas con el SLA y las medidas de E1 a E3 y una **línea base** antes del cutover. Es un requisito previo: sin medición no hay forma de saber si el diseño cumple.

**Consecuencias.**
- (+) Medidas verificables; correlación entre servicios; neutralidad frente al proveedor.
- (−) Costo de ingesta y almacenamiento; disciplina para no registrar datos sensibles.
- (−) Trabajo adicional en cada servicio.

**Cumplimiento.** Toda solicitud entrante lleva un id de correlación (prueba automática); un panel de E1 a E3 con alertas; revisión mensual de los datos medidos frente a las medidas de los escenarios.

**Notas.** Autor: equipo del proyecto. Fecha: 2026-11-30.

---

# 7. Análisis de riesgos

## 7.1 Método
- **Riesgo:** posibilidad de que una decisión estructural (o su ausencia) impida cumplir un atributo de calidad o un objetivo de negocio. Aquí solo se registran **riesgos** (inciertos y futuros). Los problemas ya ocurridos (las caídas actuales, los dobles cobros) son *problemas*, no riesgos: el diseño los resuelve y no se califican.
- **Escala:** probabilidad e impacto en 1 (bajo), 2 (medio) y 3 (alto); el riesgo es su producto.

| Impacto \ Probabilidad | Baja (1) | Media (2) | Alta (3) |
|---|---|---|---|
| **Bajo (1)** | 1 | 2 | 3 |
| **Medio (2)** | 2 | 4 | 6 |
| **Alto (3)** | 3 | 6 | 9 |

**1–2 bajo (verde) · 3–4 medio (amarillo) · 6–9 alto (rojo).** El 5, el 7 y el 8 no existen.
- **Impacto:** clientes afectados, dinero, cumplimiento regulatorio, reputación y tiempo de recuperación. **Probabilidad:** basada en la arquitectura y en la historia de incidentes del caso.
- **Apetito de riesgo:** lo define el negocio (Leeward Fintech Group), no el arquitecto. Aquí se propone que **todo riesgo medio o alto tenga mitigación**.

## 7.2 Registro de riesgos
Cada riesgo se ancla a un driver y a un componente. «Residual» es la calificación esperada **después** de aplicar la mitigación.

| ID | Riesgo | Driver | Componente | P | I | P×I | Nivel | Residual |
|---|---|---|---|---|---|---|---|---|
| R-01 | La caída de una **región** de Azure deja el ledger con RPO > 0, sin un RTO definido (la réplica entre regiones es asíncrona) y rompe el SLA del mes | D1 | BD del Ledger | 1 | 3 | **3** | Medio | 2 |
| R-02 | El bus de mensajes no es zona redundante (según el nivel) o se cae: los eventos y las notificaciones se retrasan | D1 | Bus de mensajes | 2 | 2 | **4** | Medio | 2 |
| R-03 | Identidad no disponible: nadie inicia sesión ni completa un step-up | D1 / D3 | Servicio de Identidad | 2 | 2 | **4** | Medio | 2 |
| R-04 | La contención persiste: Worker y API comparten la base del ledger y la réplica legible se retrasa | D2 | Transacciones y Ledger | 2 | 2 | **4** | Medio | 2 |
| R-05 | Reglas de riesgo mal calibradas: falsos positivos molestan al usuario o falsos negativos dejan pasar el fraude | D3 | Transacciones (Risk & Limits) | 2 | 2 | **4** | Medio | 2 |
| R-06 | Dispositivo robado y desbloqueado: el atacante supera el step-up | D3 | Servicio de Identidad | 2 | 3 | **6** | Alto | 3 |
| R-07 | Un reintento durante un failover o un webhook fuera de orden deja un pago sin estado definitivo | D1 | Transacciones (Webhook Inbox) | 2 | 3 | **6** | Alto | 3 |
| R-08 | El SLA y las medidas de E1 a E3 no se han medido y no se pueden verificar: no hay línea base | D5 | Transversal | 3 | 2 | **6** | Alto | 2 |
| R-09 | La migración del legacy (Laravel) y el cutover descuadran saldos | R4 | Transversal (migración) | 2 | 3 | **6** | Alto | 3 |
| R-10 | Fuga de datos entre tenants por un filtro mal aplicado | D4 | Clientes y Tenants | 2 | 3 | **6** | Alto | 3 |
| R-11 | CyberSource, Shufti o Twilio caídos o lentos | D1 | Integraciones externas | 2 | 2 | **4** | Medio | 2 |
| R-12 | La región de Azure elegida no la acepta el regulador (R1a): hay que rediseñar | Restricción | Transversal (plataforma) | 2 | 3 | **6** | Alto | 3 |
| R-13 | Un operador de back-office abusa de sus permisos (por ejemplo, aprueba retiros indebidos) | D3 | Clientes y Tenants (Back-office API) | 1 | 3 | **3** | Medio | 2 |
| R-14 | El equipo no domina outbox, idempotencia, mensajería y Container Apps | Preocupación | Transversal | 2 | 2 | **4** | Medio | 2 |
| R-15 | El costo de Azure (tiers Business Critical, bus, réplicas) es excesivo para una base de usuarios en descenso | Preocupación | Transversal | 2 | 2 | **4** | Medio | 2 |

## 7.3 Evaluación de riesgos
Criterios de calidad frente a los componentes críticos de la estructura (nivel 2 de C4). Cada celda es el riesgo de la matriz; cuando hay varios riesgos en una celda se toma el mayor; «—» indica que no se identificó un riesgo en esta pasada (no es lo mismo que riesgo cero).

| Criterio | Gateway | Identidad | Clientes y Tenants | Transacciones y Ledger | Notificaciones | Bus | Integraciones externas | Transversal | Total |
|---|---|---|---|---|---|---|---|---|---|
| Disponibilidad | — | 4 | — | 6 | — | 4 | 4 | — | **18** |
| Desempeño | — | — | — | 4 | — | — | — | — | **4** |
| Seguridad | — | 6 | 3 | 4 | — | — | — | 6 | **19** |
| Configurabilidad | — | — | 6 | — | — | — | — | — | **6** |
| Observabilidad | — | — | — | — | — | — | — | 6 | **6** |
| Factibilidad (costo, capacidad y migración) | — | — | — | — | — | — | — | 6 | **6** |
| **Total** | **0** | **10** | **9** | **14** | **0** | **4** | **4** | **18** | **59** |

### Evaluación filtrada (solo riesgos altos, 6–9)
| Criterio | Identidad | Clientes y Tenants | Transacciones y Ledger | Transversal | Total |
|---|---|---|---|---|---|
| Disponibilidad | — | — | 6 | — | **6** |
| Seguridad | 6 | — | — | 6 | **12** |
| Configurabilidad | — | 6 | — | — | **6** |
| Observabilidad | — | — | — | 6 | **6** |
| Factibilidad (costo, capacidad y migración) | — | — | — | 6 | **6** |
| **Total** | **6** | **6** | **6** | **18** | **36** |

### Lectura
- Los riesgos altos se concentran en lo **transversal** (medición, migración y región del regulador): son decisiones de proyecto más que de estructura.
- Entre los componentes, **Transacciones y Ledger** acumula el mayor riesgo (14), como cabe en el corazón del dinero.
- **Gateway y Notificaciones** salen sin riesgos registrados: deben revisarse en la lluvia de riesgos (por ejemplo, el Gateway como punto único de entrada).

### Temas de riesgo
1. **Sin medición no hay garantía:** R-08 y, en parte, R-04. Conecta con OB1 y OB2.
2. **Dinero y migración:** R-07 y R-09. Conectan con OB5 y la confianza del usuario.
3. **Regulación y datos:** R-10 y R-12. Conectan con OB4 y la expansión (OB3).
4. **Recuperación ante desastre:** R-01. Conecta con OB1.

## 7.4 Acciones de mitigación (riesgos medios y altos)
Todos los riesgos registrados son medios o altos, así que todos llevan acción. La estrategia es *evitar*, *mitigar*, *transferir* o *aceptar*. El costo es relativo. **Dueño:** rol propuesto.

| ID | Estrategia | Acción de mitigación | ADR | Dueño | Verificación | Costo |
|---|---|---|---|---|---|---|
| R-01 | Mitigar | Failover group a una región secundaria, con un RTO/RPO regional documentado y un runbook de DR; decidir con el negocio qué RPO regional se acepta | 002 | Líder de plataforma | Simulacro semestral de DR con RTO medido | Medio |
| R-02 | Transferir y mitigar | Elegir un nivel del bus con zona redundante; el outbox retiene los eventos y los reintenta cuando el bus vuelve | 003 | Líder de plataforma | Prueba que apaga el bus y verifica que no se pierde ningún evento | Medio |
| R-03 | Mitigar | ≥ 2 réplicas en zonas distintas; los pagos siguen con el JWT vigente (validación local) mientras Identidad se recupera | 006, 008 | Tech lead | Prueba que baja Identidad y mide el efecto sobre pagos en curso | Bajo |
| R-04 | Mitigar | Lotes pequeños a baja prioridad, reportes en la réplica legible y alerta por retraso de réplica; medir antes de añadir piezas | 005, 009 | Arquitecto | Prueba de carga con la ráfaga de E2 y el batch activo | Bajo |
| R-05 | Mitigar | Ejecutar las reglas en modo sombra y calibrarlas con datos antes de bloquear; panel de falsos positivos y de fraude | 006 | Líder de seguridad | Tasa de falsos positivos revisada cada mes | Bajo |
| R-06 | Mitigar | Vincular el segundo factor a biometría del dispositivo, permitir la revocación remota y notificar cada alta de dispositivo | 006 | Líder de seguridad | Prueba de seguridad: operación sin biometría rechazada | Medio |
| R-07 | Mitigar | Máquina de estados del pago que ignora transiciones inválidas y se apoya en la conciliación con el proveedor | 004 | Tech lead | Prueba de propiedad con eventos permutados; conciliación diaria | Medio |
| R-08 | Mitigar | Instrumentar con OpenTelemetry y tomar una línea base antes del cutover; ajustar las cifras de los escenarios con los datos medidos | 009 | Arquitecto | Panel de E1 a E3 con alertas | Bajo |
| R-09 | Mitigar | Ensayos de migración, conciliación de saldos por cuenta, cutover por etapas con rollback y ventana acordada | 004 | Product Owner y Tech lead | Cero diferencias en la conciliación del ensayo final | Alto |
| R-10 | Mitigar | RLS como segunda barrera, prueba de aislamiento entre tenants y revisión de todo acceso a datos | 007 | Líder de seguridad | Prueba automática de lectura cruzada que debe fallar | Medio |
| R-11 | Mitigar | Circuit Breaker, Retry con backoff, timeouts y degradación solo de la función afectada | 001, 003 | Tech lead | Prueba que simula la caída de cada proveedor | Bajo |
| R-12 | Evitar | Confirmar con el regulador la región aceptada **antes** de construir la infraestructura; si hace falta, elegir otra región | 008 | Product Owner | Aprobación escrita del regulador | Bajo |
| R-13 | Mitigar | RBAC, doble aprobación para retiros sobre un umbral y auditoría inmutable de cada acción | 006 | Líder de seguridad | Revisión mensual de acciones del back-office | Bajo |
| R-14 | Mitigar | *Spikes* y programación en pareja con quien domine los patrones; guías de ejemplo y capacitación | 001, 003 | Tech lead | Una práctica de *game day* por trimestre | Medio |
| R-15 | Mitigar | Modelo de costos por componente antes de aprobar los niveles; empezar con el nivel mínimo que cumple el escenario y revisar con datos | 002, 003, 008 | Arquitecto y dirección | Revisión mensual del costo frente al uso | Bajo |

## 7.5 Registro vivo y próximos pasos
El registro se versiona junto al código (por ejemplo, `docs/risks/`), con cada riesgo enlazado a su ADR y a una prueba de verificación, y se revisa **en cada incremento**, no una vez al año. Disparadores de revisión: un incidente de producción, un cambio de tenant o proveedor, la primera medición real y cualquier ADR que cambie de estado.

Esta es una primera evaluación individual. Próximos pasos: (1) una lluvia de riesgos con otra persona sobre los diagramas C4, que puede cambiar las calificaciones; (2) acordar umbrales de probabilidad con criterios observables (por ejemplo, «alta» = ocurrió en el último año); (3) confirmar los dueños reales.

---

# 8. Evaluación de arquitectura (presentación)

La arquitectura se presenta ante el comité en **máximo 20 minutos**, con dos presentadores: **A** (contexto y drivers) y **B** (diseño, decisiones y riesgos).

## 8.1 Estructura y tiempos
| # | Bloque | Min | Quién | Sección de este documento |
|---|---|---|---|---|
| 1 | Contexto del problema: negocio, usuarios y requerimientos | 3 | A | 1 |
| 2 | Drivers: metas de negocio, atributos, escenarios, restricciones y preocupaciones | 4 | A | 2, 3 y 5.2 |
| 3 | Diseño: estilo, C4 hasta componentes | 7 | B | 5 |
| 4 | Decisiones de arquitectura (ADR) | 3 | B | 6 |
| 5 | Análisis de riesgos y cierre | 3 | A | 7 |
| | **Total** | **20** | | |

## 8.2 Evaluación de la arquitectura
La arquitectura se evalúa contra los escenarios: árbol de utilidad, riesgos y no-riesgos, puntos de sensibilidad y puntos de trade-off.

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
