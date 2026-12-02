# 3. Escenarios de atributos de calidad

> Proyecto WallPay · [Índice](README.md)
>
> Cada escenario tiene 6 partes: Fuente → Estímulo → Artefacto → Ambiente → Respuesta → Medida. Se presenta primero el **escenario general** del atributo (valores posibles), luego el **escenario concreto** en una frase y, por último, la tabla. La respuesta describe **qué hace el sistema**; el **cómo** son las tácticas de la sección 4.

## 3.1 Priorización: mini árbol de utilidad
Justifica por qué se eligen estos tres atributos y sirve después para los drivers del ADD.
Cada hoja lleva (valor de negocio, riesgo técnico) en escala H/M/L.

| Atributo | Refinamiento | Escenario | (Negocio, Riesgo) |
|---|---|---|---|
| Disponibilidad | Falla de la BD del ledger | E1 | (H, H) |
| Desempeño | Contención en la carga pico (días de pago y festividades) | E2 | (H, M): el volumen es bajo (~900 usuarios), así que el riesgo técnico es medio |
| Seguridad | Toma de cuenta (*account takeover*) | E3 | (H, M) |
| Configurabilidad | Alta de una isla nueva | — (fuera de los 3 escenarios) | (H, M) |
| Observabilidad | Medir disponibilidad, latencia y errores | — (fuera de los 3 escenarios) | (H, L) |

---

## E1 – Disponibilidad
**Escenario general:** Fuente *interna: hardware/software* · Estímulo *falla: caída (crash)* ·
Ambiente *operación normal / pico* · Respuesta *detectar la falla y recuperarse sin que se convierta en fallo (failure)* ·
Medida *tiempo de detección, tiempo de recuperación, % de disponibilidad*.

**Escenario concreto:** _En la hora pico de un día de pago, el nodo primario de la base de datos del ledger se cae. El sistema detecta la
falla, promueve una réplica y continúa procesando pagos: detecta en ≤ 10 s, se recupera en ≤ 60 s, no pierde transacciones confirmadas
y no duplica cobros._

| Parte | Detalle |
|---|---|
| Fuente | Interna: falla de hardware o software en el servidor de base de datos |
| Estímulo | Caída (*crash*): el nodo primario de la BD del ledger deja de responder |
| Artefacto | Almacenamiento: BD del ledger del servicio de Transacciones |
| Ambiente | Operación normal, en la hora pico de un día de pago (día 15 o 30, al mediodía) |
| Respuesta | Detecta la falla, enmascara la caída frente al usuario (las solicitudes en curso se reintentan), continúa operando sobre la réplica e informa al operador |
| Medida | **Disponibilidad ≥ 99,95% mensual** (SLA, ≤ 21,6 min de caída no planificada al mes) · detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 para transacciones confirmadas · 0 cobros duplicados · ≤ 0,5% de solicitudes fallidas durante el failover |

> **SLA:** la empresa de desarrollo define como aceptable un **99,95% de disponibilidad mensual** del flujo de pagos (R7). Se calcula sobre caídas no planificadas: las ventanas de mantenimiento programado no cuentan. Equivale a ~21,6 min al mes, frente a las 60–90 h que hoy se estiman a partir del reporte del PO (~88–92%).

---

## E2 – Desempeño
**Escenario general:** Fuente *externa: solicitudes de usuarios* · Estímulo *llegada **periódica** de eventos* ·
Ambiente *carga pico (peak load)* · Respuesta *el sistema retorna una respuesta / atiende primero el evento de mayor prioridad* ·
Medida *latencia (p95/p99), throughput, % de solicitudes no atendidas*.

**Escenario concreto:** _Al mediodía de una quincena, los usuarios de Curazao envían una ráfaga de ~150 transferencias, pagos QR y recargas en 5 min,
mientras corre el batch de pagos recurrentes. El sistema atiende todas las solicitudes con p95 ≤ 1,5 s y p99 ≤ 3 s, sin caerse y sin perder ninguna transacción,
y difiere el trabajo no crítico._

| Parte | Detalle |
|---|---|
| Fuente | Externa: usuarios móviles autenticados de Curazao (personas y comercios), sobre una base de ~900 usuarios |
| Estímulo | Llegada periódica de una ráfaga de **~150 transferencias P2P, pagos QR y recargas en 5 min** (≈ 1 de cada 6 usuarios transacciona en la ventana del mediodía de la quincena) |
| Artefacto | Flujo de pago: API Gateway → servicio de Transacciones → ledger |
| Ambiente | Carga pico (ventana conocida: día 15 o 30 al mediodía, o festividades como diciembre y Carnaval), con el batch de recurrentes ejecutándose sobre la misma BD |
| Respuesta | Autoriza o rechaza cada pago y le da prioridad frente a las tareas diferibles (notificaciones, reportes, recurrentes) |
| Medida | p95 ≤ 1,5 s y p99 ≤ 3 s en transferencias y recargas · el 100% de las ~150 solicitudes atendidas · 0 solicitudes fallidas o perdidas · 0 caídas del servicio durante la ventana · el trabajo diferido termina en ≤ 15 min |

> **Por qué una carga tan baja:** con ~900 usuarios, el volumen no explica la lentitud. La causa es la **contención**: llamadas síncronas en cadena y el batch de recurrentes compitiendo con los pagos por la misma BD.
> El escenario lo hace explícito poniendo el batch en el ambiente, y la respuesta exige priorizar. Por eso las tácticas de la sección 4 deben ser de **gestión de recursos y prioridad**, no de escalado.
> El estímulo es una ráfaga cuantificada. No hay una línea base medida: el valor se valida al instrumentar la plataforma.
> El ambiente es **carga pico** (peak load) y no "sobrecarga": la ventana es conocida y periódica.

---

## E3 – Seguridad
**Escenario general:** Fuente *humano, externo, no identificado* · Estímulo *intento no autorizado de acceder
a servicios del sistema y de cambiar datos* · Artefacto *servicios del sistema / datos* · Ambiente *en línea, totalmente operativo* ·
Respuesta *proteger de acceso no autorizado, identificar a las partes con certeza, registrar y notificar* · Medida *exactitud de detección,
tiempo hasta detectar, cuánto del recurso se compromete*.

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
