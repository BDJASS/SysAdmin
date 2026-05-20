# Task #2000 — Asignar contraseña por default a Proveedores (barrido tabla Prov)

**Módulo:** Artículos — Catálogo de Proveedores  
**Proyecto:** SysAdmin / RestADOSASysAdmin  
**Autor:** SIS10 — JASS  
**Fecha implementación:** 2026-05-19  
**Estatus:** Implementado ✅ — Listo para ejecutar en producción

---

## Descripción

Se implementó un proceso REST de automatización que realiza un barrido sobre la tabla
`Prov` y asigna el `Id-Prov` como contraseña por default a todos los registros que
aún no tienen el campo `his-password` registrado.

El proceso **no sobreescribe** contraseñas existentes; únicamente actualiza los registros
donde `his-password` está vacío o nulo.

---

## Implementación

**Archivo:** `RestADOSASysAdmin/AppServer/PasswordDefaultProveedores.p`  
**URL REST:** `POST /Automatizaciones/PasswordDefaultProveedores`  
**Método:** POST (sin parámetros de entrada)

**Regla aplicada:**
- Campo actualizado: `Prov.his-password`
- Valor asignado: `STRING(Prov.Id-Prov)` — el mismo número de proveedor como contraseña inicial
- Condición: solo si `his-password = ""` o `his-password = ?` (nulo)

---

## Configuración para ejecutar

El proceso está controlado por un parámetro en la tabla `URL`:

**`PROV_PASS_DEFAULT`** · CHARACTER · ✅ — Habilita el proceso  
- `"1"` Habilitado · cualquier otro valor = detenido sin error

Insertar en BD antes de ejecutar:
```
URL.Parametro = "PROV_PASS_DEFAULT"
URL.Valor     = "1"
```

Una vez concluido el barrido inicial, cambiar el valor a `"0"` para deshabilitar.

---

## Parámetros de respuesta

**`oTotal`** · INTEGER — Registros de `Prov` actualizados con password default  
**`oOmitidos`** · INTEGER — Registros omitidos por bloqueo concurrente o error  
**`oMensaje`** · CHARACTER — Resumen: `"Proceso completado. Actualizados: N. Omitidos: M."`

---

## Notas técnicas

- Utiliza `USE-INDEX Idx-Prov` (índice primario único) para el barrido completo de la tabla.
- Aplica `EXCLUSIVE-LOCK NO-WAIT` por registro; si otro proceso lo tiene bloqueado en el momento, lo omite y continúa con el siguiente sin interrumpir el proceso.
- El campo `his-password` es `x(16)`; `STRING(Id-Prov)` tiene como máximo 6 dígitos, dentro del límite.
- Genera log con `LOG-MANAGER:WRITE-MESSAGE` área `"SYSADMIN"` para trazabilidad de cada registro procesado.
- Para nuevos altas de proveedor, el campo `his-password` se asigna automáticamente en el programa de alta; este proceso cubre únicamente los registros históricos existentes en producción.

---

**Desarrollado por:** SIS10 - JASS
