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
| Consistencia | Webhook duplicado | — (fuera del alcance de los 3) | (H, M) |
| Configurabilidad | Alta de una isla nueva | — | (H, M) |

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
| Medida | Detección ≤ 10 s · RTO ≤ 60 s · RPO = 0 para transacciones confirmadas · 0 cobros duplicados · ≤ 0,5% de solicitudes fallidas durante el failover |

> La medida es la de **este** estímulo (una falla de la BD), no un SLA. El caso no tiene un SLA formal: el escenario contribuye a OB1 (eliminar las caídas recurrentes que erosionan la confianza).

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

**Escenario concreto:** _Un atacante externo, con credenciales obtenidas por phishing o SIM swap, inicia sesión de noche desde un dispositivo nuevo
e intenta transferir todo el saldo a una cuenta desconocida. El sistema exige verificación adicional, retiene la transferencia, notifica al titular
y registra el intento: 0 fondos transferidos sin verificación y detección en < 2 s._

| Parte | Detalle |
|---|---|
| Fuente | Humano externo no identificado, con credenciales válidas robadas (phishing o SIM swap) |
| Estímulo | Intento no autorizado de acceder a la cuenta y transferir el saldo completo a un beneficiario nuevo |
| Artefacto | Servicio de Identidad/Login y servicio de Transacciones (pagos P2P) |
| Ambiente | En línea y totalmente operativo, en horario nocturno (00:00–05:00) |
| Respuesta | Identifica a la parte con certeza (exige un segundo factor no basado en SMS), retiene la transferencia, notifica al titular y registra el intento en la auditoría |
| Medida | 100% de las transferencias desde dispositivos nuevos pasan por verificación adicional · detección en < 2 s · notificación en < 30 s · 0 fondos transferidos sin verificación · el 100% de los intentos queda registrado de forma inmutable |
