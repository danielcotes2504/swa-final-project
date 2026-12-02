# 7. Análisis de riesgos

> Proyecto WallPay · [Índice](README.md)

_Estado: borrador. Es una **primera pasada individual**. Falta la lluvia de riesgos (*risk storming*) con otra persona sobre los diagramas C4 de la sección 5, que puede cambiar las calificaciones._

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

## 7.5 Registro vivo
El registro se versiona junto al código (por ejemplo, `docs/risks/`), con cada riesgo enlazado a su ADR y a una prueba de verificación, y se revisa **en cada incremento**, no una vez al año. Disparadores de revisión: un incidente de producción, un cambio de tenant o proveedor, la primera medición real y cualquier ADR que cambie de estado.

**Pendientes:** (1) lluvia de riesgos con otra persona sobre los diagramas C4; (2) acordar los umbrales de probabilidad con criterios observables (por ejemplo, «alta» = ocurrió en el último año); (3) confirmar dueños reales.
