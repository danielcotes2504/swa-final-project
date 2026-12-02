# 2. Identificación de atributos de calidad

> Proyecto WallPay · [Índice](README.md)

## 2.1 Criterio de selección
Se considera característica de arquitectura la que **(a)** especifica una consideración de diseño ajena al dominio,
**(b)** influye en algún aspecto estructural del diseño y **(c)** es crítica para el éxito de la aplicación.
La lista final se mantiene **lo más corta posible**, para no diseñar una arquitectura genérica que intente soportarlo todo.

## 2.2 De las preocupaciones del dominio a las características

| Preocupación del dominio (WallPay) | Objetivo | Características |
|---|---|---|
| Satisfacción y confianza del usuario ("puedo pagar cuando lo necesito") | OB1, OB5 | Disponibilidad, desempeño, tolerancia a fallas |
| Expansión a nuevas islas (*time to market*) | OB3 | Configurabilidad, extensibilidad, desplegabilidad |
| Picos de días de pago y festividades (ventaja competitiva frente al efectivo) | OB2 | Desempeño, escalabilidad, elasticidad |
| Cumplimiento regulatorio | OB4 | Seguridad, auditabilidad, legal |
| Saber si se cumple lo prometido (hoy no se mide nada) | OB1, OB2 | Observabilidad |

## 2.3 Características explícitas
Las que aparecen en los requerimientos. Cada una se amarra a su fuente.

| Fuente (RF / restricción) | Característica | Categoría |
|---|---|---|
| RF1 (MFA/OTP, PIN, biometría, sesiones), RF2 (KYC) | Seguridad (*Security*), con autenticación (*Authentication*) y autorización (*Authorization*) | Transversal |
| RF10 (logs de auditoría), RF11 (conciliación) | Auditabilidad (*Auditability*) | Transversal (parte de seguridad) |
| RF3 (ledger de doble entrada, montos bloqueados), RF11 (conciliación) | Consistencia (*Consistency*) | Comportamental |
| RF12 (alta de islas, tarifas, límites, feature flags) | Configurabilidad (*Configurability*) por tenant | Estructural |
| RF9, RF12, R5 (hoy solo inglés, con idiomas nuevos de forma paulatina; moneda y plantillas por tenant) | Localización (*Localization*) | Estructural |
| RF13 (CyberSource, Shufti, Twilio, webhooks) | Interoperabilidad (*Interoperability*) | — |
| R1, R1a (migración a Azure, datos en una región aceptada) | *Zone-based availability* y *Region-based privacy and security* | Cloud |
| RF15 (migración del legacy en Laravel y cutover) | Reemplazabilidad (*Replaceability*) | — |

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
| Escalabilidad (*Scalability*) y elasticidad (*Elasticity*) | La demanda se concentra en picos periódicos (días de pago y festividades); expansión planeada desde Curazao a otras islas | Operacional / Cloud |
| Tolerancia a fallas (*Fault Tolerance*) | Síntoma: caídas totales cuando falla la BD o el nodo de cron | Operacional |
| Recuperabilidad (*Recoverability*) | Hoy: un único datacenter y BD sin réplica. Con Azure: definir RTO/RPO por zona y por región | Operacional |
| Observabilidad (*Observability*) | La empresa no mide latencia, disponibilidad ni errores: los problemas se conocen por el PO y por reclamos. Sin medición, ninguna medida de respuesta se puede verificar | Comportamental |
| Desplegabilidad (*Deployability*) | Despliegues coordinados entre servicios | Estructural |
| Factibilidad (*Feasibility*: costo y tiempo) | Restricción implícita de todo proyecto | — |

## 2.5 Hoja de trabajo (worksheet) y top 5

| # | Característica impulsora | Explícita / implícita | Objetivo | Por qué es crítica | ¿Escenario en la sección 3? |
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
