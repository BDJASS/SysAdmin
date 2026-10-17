# Login con IP del cliente — Cambio requerido en el Front

**Proyecto:** RestADOSASysAdmin · **Autor:** SIS10 — JASS · **Fecha:** 2026-09-29
**Estatus:** Pendiente de implementar en el front ⏳

---

## 1. Por qué se necesita

Auditoría (`AuditLog`) registra la IP de quien hace login. Hoy, al entrar desde el front, PASOE
solo ve al **servidor del front** (`192.0.1.14`), por lo que todos los usuarios salen con la misma IP.
El navegador no puede conocer su propia IP; la conoce el servidor del front que lo atiende,
y debe enviarla al login.

---

## 2. Cambio en la llamada del login

**URL anterior:** `GET /RestADOSASysAdmin/rest/RestADOSASysAdmin/Usuarios?IdUser=..&HisPassword=..`

**URL nueva:**

```
GET http://192.0.1.14:8813/RestADOSASysAdmin/web/LoginSvc/Usuarios?IdUser=olds&HisPassword=olds&IpCliente=192.0.1.212
```

> ✅ = Requerido · ❌ = Opcional

**`IdUser`** · STRING · ✅ — Usuario
**`HisPassword`** · STRING · ✅ — Password
**`IpCliente`** · STRING · ❌ — IP del navegador del usuario. Si no se manda, se audita la IP de quien llama (el servidor del front)

**Respuesta:** igual que antes, `{ "ttUsuario": [ ... ] }`.

---

## 3. Cómo obtener la IP (según el tipo de front)

### Blazor Server / MVC / Razor Pages

**`Program.cs`:**

```csharp
builder.Services.AddHttpContextAccessor();

// Solo si hay proxy inverso delante del front (IIS/ARR, nginx)
builder.Services.Configure<ForwardedHeadersOptions>(o =>
    o.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto);
// ...
app.UseForwardedHeaders();   // antes de los demás middlewares
```

**Servicio de login:**

```csharp
var ip = _http.HttpContext?.Connection.RemoteIpAddress?.MapToIPv4().ToString() ?? "";
var url = "http://192.0.1.14:8813/RestADOSASysAdmin/web/LoginSvc/Usuarios"
        + $"?IdUser={Uri.EscapeDataString(user)}"
        + $"&HisPassword={Uri.EscapeDataString(pass)}"
        + $"&IpCliente={Uri.EscapeDataString(ip)}";
```

> En Blazor Server interactivo, `HttpContext` puede venir nulo dentro de un componente.
> Guardar la IP al abrir la sesión (primer render / `_Host.cshtml` / `App.razor`) en un servicio
> con alcance de circuito y usar ese valor en el login.

### Blazor WebAssembly

El navegador no puede saber su IP. El WASM debe llamar a un endpoint del **backend propio**
(API/BFF), y ese backend lee `RemoteIpAddress` y llama a PASOE con `IpCliente` como arriba.

---

## 4. Si hay proxy inverso delante del front

Sin configuración, `RemoteIpAddress` será la IP del proxy, no la del usuario.

**nginx:** `proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;`
**IIS con ARR:** *Application Request Routing Cache → Server Proxy Settings → Preserve client IP in the following header* = `X-Forwarded-For`

Y en el front, `UseForwardedHeaders` (sección 3).

---

## 5. Cómo validar

1. Login desde una laptop → en `AuditLog` el último registro debe decir `Login exitoso [IP-de-esa-laptop]`.
2. Repetir desde otra máquina → debe salir su IP, distinta a la anterior.
3. Si sale `192.0.1.14` o `127.0.0.1` → el front no está leyendo la IP correcta (revisar proxy / `UseForwardedHeaders`).
4. Probar también un login fallido: debe seguir respondiendo igual que antes.

---

## 6. Notas

- `IpCliente` es informativo: quien llame directo al servicio puede mandar cualquier valor.
- IPv6: puede llegar como `::1` o `::ffff:192.0.1.212`; `MapToIPv4()` limpia el prefijo.
- El campo de auditoría es `x(30)`: `Login exitoso [IP]` se recorta a 30 caracteres.
- El servicio anterior (`/rest/.../Usuarios`) sigue disponible y también acepta `IpCliente`.

---
**Desarrollado por:** SIS10 - JASS
