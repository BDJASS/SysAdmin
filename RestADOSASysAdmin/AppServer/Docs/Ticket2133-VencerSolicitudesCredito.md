# Ticket #2133 — Actualización automática de estatus "Nueva" → "Vencida" después de 72 horas hábiles

**Módulo:** Gestión de Créditos  
**Proyecto:** SysAdmin / RestADOSASysAdmin  
**Autor:** SIS10 — JASS  
**Fecha implementación:** 2026-05-18  
**Última actualización:** 2026-05-19 — Regla cambiada a 5 días calendario (ver §3.1 y §4)  
**Estatus ticket:** Implementado ✅ — Pendiente de análisis parcial (ver sección 7)

---

## 1. Descripción

Se requiere implementar una regla automática que cambie el estatus de las solicitudes
en estado **"Nueva"** a **"Vencida"** una vez transcurridas **72 horas** desde su creación,
en caso de que no hayan sido gestionadas.

> **Nota interna:** La regla real implementada es **5 días calendario** (incluye fines de
> semana) para dar margen operativo al equipo. Al usuario/cliente se le sigue comunicando
> como "72 horas" sin cambio en la comunicación externa.

**Objetivo:** Mantener actualizado el flujo de solicitudes, evitando acumulación de
registros sin atención y facilitando la priorización de casos vigentes.

---

## 2. Alcance

- Evaluar el tiempo transcurrido desde la fecha de creación de la solicitud.
- Cambiar automáticamente el estatus de **Nueva (1)** a **Vencida (5)** al cumplir 5 días calendario desde `FecReg`.

---

## 3. Criterios de aceptación (según ticket original)

- Toda solicitud en estatus **Nueva (1)** cambia automáticamente después de 72 horas sin gestión.
- El cambio de estatus se realiza **sin intervención manual**.
- El cálculo de las 72 horas se basa en la fecha de creación del registro.
- El conteo de tiempo es continuo según el ticket; **la regla real implementada usa 5 días calendario para dar margen operativo** (ver sección 3.1).

---

## 3.1 Mejoras propuestas en la implementación (fuera del ticket original)

Las siguientes decisiones **no estaban en la descripción original del ticket** y fueron
planteadas e implementadas durante el desarrollo:

**a) Regla de 5 días calendario en lugar de 72 horas estrictas**
El ticket indica "72 horas" sin precisar si incluye fines de semana. La implementación
inicial usó horas hábiles (Lun-Vie); posteriormente, el equipo de Créditos solicitó
cambiar a **5 días calendario** (incluye sábado y domingo) para tener mayor margen
operativo. Al usuario/cliente se le sigue comunicando como "72 horas" sin cambio
en la comunicación externa.  
_(Ajuste documentado: 2026-05-19)_

**b) Notificación por correo al equipo de Créditos**
No estaba contemplado en el ticket. Se implementó un correo resumen enviado
automáticamente al equipo cada vez que la ejecución genere vencimientos, indicando
qué solicitudes fueron afectadas y que el cliente no fue notificado.
Destinatarios: Jazmín, Raquel, Nidia y Sistemas.

**c) Horario y frecuencia de ejecución**
El ticket no especifica cuándo ni con qué frecuencia correr el proceso.
Se propuso ejecutarlo de **Lunes a Viernes, de 08:00 a 18:00 hrs, cada 3 horas**
(08:00 · 11:00 · 14:00 · 17:00), pendiente de configurar en el scheduler del servidor.

---

## 4. Reglas de negocio implementadas

**Regla única (desde 2026-05-19):**

- `(TODAY - SolCred.FecReg) >= 5` → se cambia a **Vencida (5)**.
- Aplica a **todas** las solicitudes en estatus Nueva (1), independientemente de si tienen hora registrada o no.
- El conteo es en **días calendario** — sábados y domingos **sí** se contabilizan.

*Ejemplo: solicitud creada el miércoles → vence el lunes de la semana siguiente (5 días después).*

> Al usuario/cliente se le comunica el tiempo límite como **"72 horas"** sin cambio en la comunicación externa.

---

## 5. Programa implementado

**Archivo:** `RestADOSASysAdmin/AppServer/VencerSolicitudesCredito.p`  
**URL REST:** `/Automatizaciones/VencerSolicitudesCredito`  
**Método:** POST (sin parámetros de entrada)

#### Parámetros de salida

**`oTotal`** · INTEGER — Número de solicitudes vencidas en la ejecución  
**`oMensaje`** · CHARACTER — Resumen del proceso (`"Proceso completado. Vencidas: N. Omitidas: M."`)

---

## 6. Configuración mediante tabla `URL`

> ✅ = Requerido · ❌ = Opcional

**`SOLCRED_AUTO_VENCER`** · CHARACTER · ✅ — Habilita o deshabilita el proceso
- `"1"` Habilitado · cualquier otro valor = Proceso detenido sin error

**`SOLCRED_VENCER_CORREOS`** · CHARACTER · ❌ — Lista de correos destino del resumen
- Formato: `"correo1@dom;correo2@dom"` (separados por `;`, sin espacios)
- Si no existe el parámetro, usa la lista fija: Jazmín, Raquel, Nidia + desarrollo10

**Lista fija de correos (si no existe el parámetro):**
- `jguajardo@adosa.com.mx` — Jazmín
- `rcervantes@adosa.com.mx` — Raquel
- `creditos2@adosa.com.mx` — Nidia
- `desarrollo10@adosa.com.mx` — Sistemas (siempre incluido)

---

## 7. Programación de ejecución (Scheduler)

El proceso debe ejecutarse automáticamente de acuerdo con la siguiente regla:

| Parámetro     | Valor                        |
|---------------|------------------------------|
| Días          | Lunes a Viernes              |
| Horario       | 08:00 am — 06:00 pm          |
| Frecuencia    | Cada 3 horas                 |
| Ejecuciones   | 08:00 · 11:00 · 14:00 · 17:00 |

> **Pendiente:** Configurar el job en el scheduler del servidor (SysAdmin / TaskRunner).
> La URL a invocar es `POST /Automatizaciones/VencerSolicitudesCredito`.

---

## 8. Correo de notificación

- Se envía **un solo correo resumen** por ejecución si hubo al menos un vencimiento.
- Si no hubo vencimientos en la ejecución, **no se envía correo**.
- El correo incluye tabla con: ID Solicitud, Razón Social, RFC, Fecha de Registro, Días/Horas hábiles sin respuesta.
- Se incluye aviso visible: *"Esta información es exclusiva para el equipo de Créditos. El cliente no ha sido notificado."*

---

## 9. Puntos pendientes de análisis

### 9.1 Reenvío de invitación desde estatus Vencida

El ticket original incluye como criterio de aceptación:

> *"En estatus 'Vencida' que nos permita hacer el reenvío de 'invitación'"*

**Comportamiento actual documentado:**

Al crear una solicitud el front-end dispara automáticamente un correo de invitación
al cliente y/o al responsable para que den seguimiento y completen el formulario.

Mientras la solicitud está en estatus **Nueva (1)** o **En seguimiento (2)**, el botón
de reenvío de invitación está disponible. Permite reenviar la liga a más destinatarios
para que únicamente den seguimiento (no crean nuevos registros).

En solicitudes **Rechazadas (4)** ese botón fue deshabilitado intencionalmente,
ya que una solicitud rechazada no debe continuar su flujo.

**Situación con estatus Vencida (5):**
El botón de reenvío no está habilitado para solicitudes Vencidas actualmente.
El criterio del ticket solicita que se habilite, pero **requiere definición de negocio** antes de implementar.

**Pendiente analizar / definir con el área:**
- ¿El reenvío de invitación en una solicitud Vencida reactiva su estatus a Nueva o solo notifica?
- ¿Cualquier usuario del equipo puede reenviar, o solo un perfil específico (ej. Créditos)?
- ¿Se requiere algún registro/bitácora del reenvío?

---

### 9.2 Reactivación de solicitudes Vencidas

**Comportamiento actual del botón de autorización (botón verde):**

El botón verde de autorización permite: **Guardar** (avance en revisión), **Rechazar** o **Autorizar**.

Para solicitudes en estatus **Rechazada (4)**, el botón devuelve el mensaje:

> *"La solicitud fue Rechazada. Para modificarla contacte al Área de Créditos."*

y bloquea cualquier acción. Este mismo comportamiento fue implementado para
estatus **Vencida (5)**:

> *"La solicitud se encuentra Vencida. Es necesario crear una nueva Solicitud."*

Por lo tanto, una solicitud Vencida **no puede avanzar en el flujo actual**;
la única opción disponible hoy es crear un nuevo registro (permitido porque
la validación de duplicados no bloquea estatus 4 ni 5).

**Pendiente analizar / definir con el área:**
- ¿El flujo esperado para una solicitud Vencida es **crear un nuevo registro**, igual que para las Rechazadas? De ser así, el comportamiento actual ya es correcto y no requiere cambio.
- Si se requiere **reactivar** en lugar de crear nuevo: ¿Quién puede hacerlo? ¿Cualquier usuario, solo Créditos, o un supervisor?
- En caso de reactivación, ¿regresa al estatus **Nueva (1)** o directamente a **En seguimiento (2)**?
- ¿Se requiere capturar un motivo de reactivación para trazabilidad?

---

### 9.3 Validación de antecedentes al crear nueva solicitud (Vencida / Rechazada)

**Situación actual:** Al crear una solicitud nueva se valida que no exista otra activa
con la misma Razón Social, RFC o Correo en estatus 1, 2 o 3. **No se valida** si ya
existe un antecedente en estatus Vencida (5) o Rechazada (4).

Esto es intencional para Rechazadas, donde se permite re-aplicar. Para Vencidas
el comportamiento es el mismo por herencia de esa lógica.

**Pendiente analizar / definir con el área:**
- ¿Se debe mostrar un aviso informativo al equipo cuando se crea una solicitud y ya existe
  un antecedente vencido o rechazado con la misma Razón Social / RFC?
- ¿El aviso es solo visual en pantalla o también por correo al equipo de Créditos?
- ¿Se bloquea la creación o es solo informativo?

---

### 9.4 Visibilidad de solicitudes Vencidas en el card de Gestión de Solicitudes

**Situación actual:** Las solicitudes en estatus Vencida (5) **solo son visibles en el
grid** (lista/tabla). No aparecen en el componente de **card** de la pantalla de
Gestión de Solicitudes.

**Pendiente analizar / definir:**
- ¿Se deben mostrar las solicitudes Vencidas en el card de gestión?
- De mostrarse, ¿con qué estilo visual (color, etiqueta, badge)?
- **Tipo de ajuste:** Probablemente es un cambio de **front-end** en el filtro o
  configuración del componente card. Revisar con el equipo de front si el filtro
  de estatus excluye el 5 o si el card tiene un límite de estatus configurado.

---

## 10. Notas técnicas

- La regla `(TODAY - SolCred.FecReg) >= 5` usa resta de fechas en OpenEdge que devuelve un INTEGER de días calendario.
- El campo `SolCred.Hora` (INTEGER) sigue existiendo en la tabla pero ya no se usa para calcular el vencimiento; se guarda en `ttVencidas` para referencia en el correo.
- El proceso usa `EXCLUSIVE-LOCK NO-WAIT` para no bloquear a otros usuarios; si un registro
  está en uso en el momento de la ejecución, se omite y se cuenta en `oMensaje` como "Omitida".
- Registro en log: `LOG-MANAGER:WRITE-MESSAGE` con área `"SYSADMIN"`.
