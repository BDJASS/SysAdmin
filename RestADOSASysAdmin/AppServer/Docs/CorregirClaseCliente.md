# CorregirClaseCliente — Asignación automática de Responsable y Clase a clientes sin clasificar

**Módulo:** Gestión de Clientes / Cartera  
**Proyecto:** CYC / RestADOSACyc  
**Autor:** SIS10 — JASS  
**Fecha implementación:** 2026-05-29  
**Estatus:** Implementado ✅

---

## 1. Descripción

Proceso utilitario para detectar y corregir clientes que no tienen asignado `Id-ClaseCte`
en la tabla `Cliente`. El programa opera en dos fases secuenciales:

1. **Asignación de Responsable** — Si el cliente no tiene `Id-Resp`, lo determina
   automáticamente a partir de la ciudad, estado y giro del cliente.
2. **Asignación de Clase** — Una vez conocido el responsable (propio o derivado),
   asigna la clase de cliente correspondiente.

El proceso expone dos endpoints REST:

- `GET` → Vista previa sin modificar datos (diagnóstico / validación).
- `POST` → Ejecución real de las correcciones, cliente por cliente en transacciones independientes.

---

## 2. Alcance

- Aplica **únicamente a clientes activos** (`Cliente.Activo = TRUE`).
- Solo procesa clientes donde `Id-ClaseCte = 0` o no está asignado.
- Clientes con responsable asignado pero sin clase son incluidos en el proceso.
- Clientes cuyo responsable no tiene mapeo de clase definido quedan **sin actualizar**
  y se registran en el detalle para revisión manual.

---

## 3. Reglas de negocio

### 3.1 Determinación del Responsable (cuando `Id-Resp = 0`)

El responsable se determina consultando la tabla `Ciudad` a partir de `Cliente.Id-Ciudad`:

| Condición | Responsable asignado |
|---|---|
| Sin ciudad (`Id-Ciudad = 0`) | **1** — caso base, sin mapeo de clase |
| `Id-Giro = 45` (Contado) | **30** |
| `Ciudad.Id-Estado = "019"` AND `Ciudad.CveZona = 1` | **33** — Local |
| Cualquier otro | **9** — Foráneo |

> Si la ciudad no existe en la tabla `Ciudad`, se asigna Responsable **1** como fallback.

### 3.2 Derivación de Clase desde Responsable

| Responsable | Clase asignada |
|---|---|
| 9  | **2** |
| 33 | **1** |
| 30 | **3** |
| 1 u otro sin regla | **Sin asignación** — requiere revisión manual |

---

## 4. Programa implementado

**Archivo:** `RestADOSACyc/AppServer/CorregirClaseCliente.p`  
**URL base REST:** `/RestADOSACyc/CorregirClaseCliente`

---

### 4.1 GET — Vista previa (sin modificar datos)

**Endpoint:** `GET /CorregirClaseCliente/GetCorregirClase`

> ✅ = Requerido · ❌ = Opcional

**Parámetros de entrada**

**`pSoloSinResp`** · INTEGER · ❌ — Filtra el universo de clientes a mostrar
- `0` Todos sin clase (con o sin responsable) — **valor por defecto**
- `1` Solo los que además no tienen responsable asignado

**Parámetros de salida**

**`ttDetalle`** · TABLE — Un registro por cliente detectado

**`NumCliente`** · INTEGER — Id del cliente  
**`NombreCliente`** · CHARACTER — Razón social  
**`RespAnterior`** · INTEGER — Responsable actual antes del proceso  
**`RespNuevo`** · INTEGER — Responsable que se asignaría  
**`ClaseAnterior`** · INTEGER — Clase actual (0 o vacío)  
**`ClaseNueva`** · INTEGER — Clase que se asignaría (`0` = sin mapeo)  
**`Motivo`** · CHARACTER — Descripción de la regla aplicada o razón de omisión

---

**`ttResumen`** · TABLE — Contadores globales del diagnóstico

**`Descripcion`** · CHARACTER — Etiqueta del contador  
**`Cantidad`** · INTEGER — Valor acumulado

Registros del resumen:

| Descripcion | Significado |
|---|---|
| `Sin responsable (se derivará de ciudad)` | Clientes sin `Id-Resp` |
| `Con responsable, sin clase` | Tienen resp pero no clase |
| `Sin mapeo de clase (Resp sin regla)` | No serán actualizados |
| `Total detectados` | Suma de los dos primeros |
| `Se actualizarían` | Total − sin mapeo |

---

### 4.2 POST — Ejecución de correcciones

**Endpoint:** `POST /CorregirClaseCliente/PostCorregirClase`

> ✅ = Requerido · ❌ = Opcional

**Parámetros de entrada**

**`pSoloSinResp`** · INTEGER · ❌ — Limita qué clientes procesar (mismo criterio que el GET)
- `0` Todos sin clase — **valor recomendado para ejecución completa**
- `1` Solo los sin responsable — útil para ejecutar en dos pasadas

**Parámetros de salida**

**`pMsg`** · CHARACTER — Resumen textual: `"N clientes actualizados. M omitidos sin mapeo de clase."`  
**`pActualizados`** · INTEGER — Clientes que recibieron Responsable + Clase correctamente  
**`pSinMapeo`** · INTEGER — Clientes omitidos por no tener regla de clase para su responsable  
**`ttDetalle`** · TABLE — Detalle completo de lo procesado (mismos campos que el GET)

---

## 5. Flujo de ejecución recomendado

### Primera ejecución — diagnóstico

```
GET /CorregirClaseCliente/GetCorregirClase?pSoloSinResp=0
```

Revisar `ttResumen.Cantidad` donde `Descripcion = "Sin mapeo de clase"`.
Si hay registros en esa categoría, revisar el `ttDetalle` para identificar
qué responsables no tienen clase definida y definir la regla antes de ejecutar.

### Segunda ejecución — aplicar correcciones

**Pasada 1** — primero los que no tienen responsable ni clase:
```
POST /CorregirClaseCliente/PostCorregirClase?pSoloSinResp=1
```

**Pasada 2** — los que ya tenían responsable pero les faltaba clase:
```
POST /CorregirClaseCliente/PostCorregirClase?pSoloSinResp=0
```

> También se puede ejecutar directamente con `pSoloSinResp=0` en una sola pasada.

### Verificación final
```
GET /CorregirClaseCliente/GetCorregirClase?pSoloSinResp=0
```
El resumen debe devolver `"Total detectados" = 0` si todos quedaron corregidos.

---

## 6. Configuración para AppScheduler

Si se desea ejecutar de forma periódica (p. ej. noche de lunes a viernes):

| Parámetro | Valor sugerido |
|---|---|
| Endpoint | `POST /RestADOSACyc/CorregirClaseCliente/PostCorregirClase` |
| Parámetro | `pSoloSinResp=0` |
| Frecuencia | Diaria (hora de baja actividad, p. ej. 02:00 am) |
| Días | Lunes a Viernes |

> El proceso es idempotente: si no hay clientes sin clase, no modifica nada y termina
> normalmente devolviendo `pActualizados = 0`.

---

## 7. Notas técnicas

- **Transacciones independientes por cliente** — el proceso recopila primero todos los IDs
  en `ttPendientes` (NO-LOCK) y luego actualiza cada uno con `EXCLUSIVE-LOCK` en su propia
  transacción. Esto evita bloqueos prolongados sobre la tabla `Cliente`.

- **Sin ACCUMULATE ni b-mov** — la lógica de determinación de responsable es puramente
  por campos del cliente (`Id-Ciudad`, `Id-Giro`) y la tabla `Ciudad`. No depende de
  movimientos contables.

- **Clientes inactivos excluidos** — el filtro `AND Cliente.Activo` excluye explícitamente
  los clientes dados de baja. Si se necesita incluirlos, eliminar esa condición del WHERE.

- **Responsable 1 sin clase** — los clientes que caen en el caso base (sin ciudad válida)
  quedan con `Id-Resp = 1` pero **sin clase asignada**. Estos deben revisarse manualmente
  ya que no hay una regla de negocio definida para ese responsable.

- **Campo `Ciudad.CveZona`** — la distinción Local/Foráneo depende del campo `CveZona = 1`
  en combinación con `Id-Estado = "019"`. Cualquier cambio en esta regla debe actualizarse
  tanto en este programa como en el proceso de alta de clientes que utiliza la misma lógica.

---

**Desarrollado por:** SIS10 - JASS
