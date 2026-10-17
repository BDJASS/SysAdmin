/*------------------------------------------------------------------------
    File        : LoginUsuarioHandler.cls
    Purpose     : Login por WEB transport (WebHandler) para poder leer la IP
                  REAL del cliente desde el request HTTP. Reusa la logica de
                  usuario.p (loginUsuario) sin duplicarla.
    Description : GET <uri>?IdUser=..&HisPassword=..
                  Misma entrada y misma salida JSON que el GET /Usuarios del
                  adaptador REST clasico: { "ttUsuario": [ ... ] }.
    Notes       : - La IP sale, en orden, de: query IpCliente (la manda el front),
                    header X-Forwarded-For (proxy), direccion remota del request.
                  - El adaptador REST clasico (usuario.pidl) sigue intacto;
                    IpCliente por query queda como respaldo en esa ruta.
                  - Ver Docs/LoginUsuarioHandler.md (registro y cutover).
    Author(s)   : sis10
    Created     : Tue Sep 29 2026
  ----------------------------------------------------------------------*/

USING OpenEdge.Web.WebHandler.
USING OpenEdge.Web.IWebRequest.
USING OpenEdge.Web.WebResponse.
USING OpenEdge.Web.WebResponseWriter.
USING OpenEdge.Net.HTTP.StatusCodeEnum.
USING Progress.Json.ObjectModel.JsonObject.
USING Progress.Lang.*.

BLOCK-LEVEL ON ERROR UNDO, THROW.

CLASS LoginUsuarioHandler INHERITS WebHandler:

    {usuario.i}

    METHOD OVERRIDE PROTECTED INTEGER HandleNotAllowedMethod(INPUT poRequest AS IWebRequest):
        RETURN Responde(405, "Metodo no permitido.").
    END METHOD.

    METHOD OVERRIDE PROTECTED INTEGER HandleNotImplemented(INPUT poRequest AS IWebRequest):
        RETURN Responde(501, "No implementado.").
    END METHOD.

    METHOD OVERRIDE PROTECTED INTEGER HandleGet(INPUT poRequest AS IWebRequest):
        DEFINE VARIABLE cIdUser AS CHARACTER   NO-UNDO.
        DEFINE VARIABLE cPass   AS CHARACTER   NO-UNDO.
        DEFINE VARIABLE cIp     AS CHARACTER   NO-UNDO.
        DEFINE VARIABLE hProc   AS HANDLE      NO-UNDO.
        DEFINE VARIABLE oJson   AS JsonObject  NO-UNDO.
        DEFINE VARIABLE oResp   AS WebResponse NO-UNDO.
        DEFINE VARIABLE oWriter AS WebResponseWriter NO-UNDO.

        cIdUser = poRequest:URI:GetQueryValue("IdUser").
        cPass   = poRequest:URI:GetQueryValue("HisPassword").
        cIp     = poRequest:URI:GetQueryValue("IpCliente").
        IF cIp = "" OR cIp = ? THEN cIp = ObtenIp(poRequest).

        EMPTY TEMP-TABLE ttUsuario.

        RUN usuario.p PERSISTENT SET hProc.
        RUN loginUsuario IN hProc (INPUT cIdUser, INPUT cPass, INPUT cIp,
                                   OUTPUT TABLE ttUsuario).

        oJson = NEW JsonObject().
        TEMP-TABLE ttUsuario:WRITE-JSON("JsonObject", oJson).

        oResp = NEW WebResponse().
        ASSIGN oResp:StatusCode  = INTEGER(StatusCodeEnum:OK)
               oResp:ContentType = "application/json"
               oResp:Entity      = oJson.
        oWriter = NEW WebResponseWriter(oResp).
        oWriter:Open().
        oWriter:Close().

        RETURN 0.

        CATCH e AS Progress.Lang.Error:
            RETURN Responde(500, e:GetMessage(1)).
        END CATCH.

        FINALLY:
            IF VALID-HANDLE(hProc) THEN DELETE PROCEDURE hProc.
        END FINALLY.
    END METHOD.

    /* IP del cliente cuando el front no manda IpCliente:
       X-Forwarded-For (primer valor) o direccion remota. */
    METHOD PRIVATE CHARACTER ObtenIp(INPUT poRequest AS IWebRequest):
        DEFINE VARIABLE cIp AS CHARACTER NO-UNDO.

        IF poRequest:HasHeader("X-Forwarded-For") THEN
            cIp = TRIM(ENTRY(1, poRequest:GetHeader("X-Forwarded-For"):Value, ",")).

        IF cIp = "" OR cIp = ? THEN
            cIp = poRequest:RemoteAddress.

        RETURN (IF cIp = ? THEN "" ELSE cIp).
    END METHOD.

    METHOD PRIVATE INTEGER Responde(INPUT piStatus AS INTEGER, INPUT pcMsg AS CHARACTER):
        DEFINE VARIABLE oJson   AS JsonObject  NO-UNDO.
        DEFINE VARIABLE oResp   AS WebResponse NO-UNDO.
        DEFINE VARIABLE oWriter AS WebResponseWriter NO-UNDO.

        oJson = NEW JsonObject().
        oJson:Add("message", pcMsg).

        oResp = NEW WebResponse().
        ASSIGN oResp:StatusCode  = piStatus
               oResp:ContentType = "application/json"
               oResp:Entity      = oJson.
        oWriter = NEW WebResponseWriter(oResp).
        oWriter:Open().
        oWriter:Close().
        RETURN 0.
    END METHOD.

END CLASS.
