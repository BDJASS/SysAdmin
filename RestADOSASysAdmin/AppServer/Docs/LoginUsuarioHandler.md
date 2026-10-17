# LoginUsuarioHandler — Login por WEB transport (IP real del cliente)

**Proyecto:** RestADOSASysAdmin · **Autor:** SIS10 — JASS · **Fecha:** 2026-09-29
**Estatus:** Código listo, SIN compilar ni probar ⏳

## Qué hace
`AppServer/LoginUsuarioHandler.cls` (WebHandler) recibe `GET ?IdUser=..&HisPassword=..`,
saca la IP del request HTTP (`X-Forwarded-For` o `RemoteAddress`) y ejecuta
`usuario.p → loginUsuario` (misma lógica, incluida la auditoría con IP y device).
Responde `{ "ttUsuario": [ ... ] }` como el adaptador REST clásico.
El adaptador clásico (`/rest/RestADOSASysAdmin/Usuarios`) queda intacto.

## Registro
1. Compilar `LoginUsuarioHandler.cls` (Project > Build Automatically).
2. El mapeo del handler ya está en el proyecto:
   `PASOEContent/WEB-INF/adapters/web/LoginSvc/LoginSvc.handlers` (uri `/Usuarios` → clase `LoginUsuarioHandler`).
3. Publicar el proyecto a la instancia PASOE (vista Servers > Add and Remove > Publish).
4. URL resultante: `http://192.0.1.14:8813/RestADOSASysAdmin/web/LoginSvc/Usuarios?IdUser=..&HisPassword=..`

## Cutover sin tocar el front (mantener `/rest/RestADOSASysAdmin/Usuarios`)
Solo por reescritura de URL en Tomcat (RewriteValve) hacia `/RestADOSASysAdmin/web/LoginSvc/Usuarios`,
o bien cambiar la URL en el front (una línea). Por probar.

## Validación obligatoria antes del cutover
1. Guardar la respuesta actual del login (usuario válido, password malo, usuario vacío).
2. Llamar al handler con los mismos casos y **comparar JSON, status HTTP y tipos** (fechas `FecReg`, lógicos).
3. Probar un password con `ñ`/acentos: el adaptador y el handler pueden decodificar distinto.
4. Confirmar en `AuditLog`: `Respuesta = Login exitoso [IP]`.

## Diferencias conocidas / por verificar
- Errores (`AppError`): el adaptador devuelve su propio formato; el handler devuelve `{"message": "..."}` con 500.
- Nombres `RemoteAddress`, `HasHeader/GetHeader` según API de OpenEdge 12.8 (sin verificar aquí).

---
**Desarrollado por:** SIS10 - JASS
