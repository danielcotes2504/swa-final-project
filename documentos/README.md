# Caso de estudio: WallPay (Leeward Fintech Group)

> **Nota:** caso basado en una plataforma real. El nombre de la empresa y del producto están enmascarados; los proveedores externos usan su nombre real.

---

## Documento del proyecto

| # | Sección | Archivo | Estado |
|---|---|---|---|
| 1 | Contexto del problema (incluye requerimientos funcionales y métricas) | [01-contexto-del-problema.md](01-contexto-del-problema.md) | Primer borrador |
| 2 | Identificación de atributos de calidad | [02-atributos-de-calidad.md](02-atributos-de-calidad.md) | Primer borrador |
| 3 | Escenarios de atributos de calidad | [03-escenarios-de-calidad.md](03-escenarios-de-calidad.md) | Borrador |
| 4 | Tácticas y patrones | [04-tacticas-y-patrones.md](04-tacticas-y-patrones.md) | Borrador |
| 5 | Diseño de arquitectura (ADD + C4) | [05-diseno-de-arquitectura.md](05-diseno-de-arquitectura.md) | Borrador |
| 6 | Decisiones de arquitectura (ADR) | [06-decisiones-de-arquitectura.md](06-decisiones-de-arquitectura.md) | Borrador |
| 7 | Análisis de riesgos | [07-analisis-de-riesgos.md](07-analisis-de-riesgos.md) | Borrador |
| 8 | Evaluación de arquitectura (presentación) | [08-evaluacion-de-arquitectura.md](08-evaluacion-de-arquitectura.md) | Borrador |

Requisitos de cada sección: [`../00-enunciado-proyecto-curso.md`](../00-enunciado-proyecto-curso.md).

---

## Glosario de nombres

| Nombre | Rol |
|---|---|
| **Leeward Fintech Group** | Empresa dueña de la plataforma (nombre enmascarado) |
| **WallPay** | Producto: billetera digital y app de pagos móviles (nombre enmascarado) |
| **CyberSource** | Pasarela de pagos con tarjeta (Visa/Mastercard, con autenticación 3-D Secure) |
| **Shufti** | Proveedor de verificación de identidad (KYC): documento, selfie y background checks, vía journey web con callbacks |
| **Twilio** | Proveedor de SMS y OTP |

Otros servicios externos: proveedor de email y proveedor de push notifications.

---

## Pendientes / ideas para seguir
- Diagramas C4 del TO-BE recomendado: hechos (`../diagramas/`). Quedan los del AS-IS y del TO-BE propuesto por la empresa, si se quieren.
- Afinar las medidas de respuesta y validar las cifras para que sean coherentes entre sí.
- Validar con la empresa de desarrollo el SLA de 99,95% y las cifras de ataque de E3 (1.000 RPM, 10 IP, 5 intentos).
