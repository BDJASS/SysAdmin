@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : PasswordDefaultProveedores.p
    URL         : /Automatizaciones/PasswordDefaultProveedores
    Module      : SysAdmin - Automatizaciones de Proveedores
    Purpose     : Barrido sobre la tabla Prov para asignar contrasena
                  por default (Id-Prov como password) a los registros
                  que aun no tienen contrasena registrada.

    Description :
       - **POST** PasswordDefaultProveedores : Recorre Prov WHERE
                  his-password = "" o ? y asigna STRING(Id-Prov).
                  Solo actualiza; no sobreescribe passwords ya existentes.

    Notes       :
       - Controlado por URL.Parametro = "PROV_PASS_DEFAULT"  Valor="1"
       - Proceso de un solo uso / migracion de datos historicos.
         Una vez que todos los registros tengan password se puede
         deshabilitar el parametro.
    --------------------------------------------------------------------------
    Historial de cambios:
    --------------------------------------------------------------------------
    Fecha       Autor   Ticket   Descripcion
    ----------  ------  -------  ----------------------------------------------
    2026-05-19  SIS10            Creacion. Barrido inicial para asignar
                                 his-password = Id-Prov a proveedores sin
                                 contrasena. Nuevo campo agregado a tabla Prov.
    2026-05-19  SIS10            Fix: bfProv.Id-Prov accedido despues de RELEASE
                                 causaba que CATCH disparara iOmitidos en cada
                                 registro actualizado. Se agrego variable local
                                 iIdProvActual para capturar el Id antes de RELEASE.
  ----------------------------------------------------------------------*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* **********************  Main Procedure (REST)  ********************* */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PasswordDefaultProveedores:
    /*------------------------------------------------------------------------------
     Purpose: Asignar contrasena por default (Id-Prov) a proveedores sin password.
     Notes:   POST sin parametros de entrada.
              Solo actualiza registros con his-password = "" o ?.
              No sobreescribe passwords ya asignados.
    ------------------------------------------------------------------------------*/
    DEFINE OUTPUT PARAMETER oTotal      AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER oOmitidos   AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER oMensaje    AS CHARACTER NO-UNDO.

    DEFINE VARIABLE cHabilitado   AS CHARACTER NO-UNDO INITIAL "0".
    DEFINE VARIABLE iActualizados AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE iOmitidos     AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE lOk           AS LOGICAL   NO-UNDO.
    DEFINE VARIABLE iIdProvActual AS INTEGER   NO-UNDO INITIAL 0.

    DEFINE BUFFER bfProv FOR Prov.

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> PasswordDefaultProveedores inicio &1", STRING(NOW))
    ).

    /* ===== Verificar si el proceso esta habilitado ===== */
    FIND FIRST URL WHERE URL.Parametro = "PROV_PASS_DEFAULT" NO-LOCK NO-ERROR.
    IF AVAILABLE URL THEN
        cHabilitado = URL.Valor.

    IF cHabilitado <> "1" THEN DO:
        ASSIGN
            oTotal    = 0
            oOmitidos = 0
            oMensaje  = "Proceso deshabilitado. Activar URL: PROV_PASS_DEFAULT = '1'.".
        RETURN.
    END.

    /* ===== Barrido: solo proveedores sin password ===== */
    FOR EACH Prov
        USE-INDEX Idx-Prov
        WHERE (Prov.his-password = "" OR Prov.his-password = ?)
        NO-LOCK:

        FIND FIRST bfProv
            WHERE bfProv.Id-Prov = Prov.Id-Prov
            EXCLUSIVE-LOCK NO-WAIT NO-ERROR.

        IF LOCKED bfProv THEN DO:
            iOmitidos = iOmitidos + 1.
            LOG-MANAGER:WRITE-MESSAGE(
                SUBSTITUTE("  OMITIDO (bloqueado) Id-Prov=&1", STRING(Prov.Id-Prov))
            ).
            NEXT.
        END.

        IF NOT AVAILABLE bfProv THEN DO:
            iOmitidos = iOmitidos + 1.
            NEXT.
        END.

        /* Doble check: no sobreescribir si ya tiene password */
        IF bfProv.his-password <> "" AND bfProv.his-password <> ? THEN DO:
            RELEASE bfProv.
            NEXT.
        END.

        /* Guardar Id antes del RELEASE para usarlo en el log */
        iIdProvActual = bfProv.Id-Prov.

        DO TRANSACTION ON ERROR UNDO, NEXT:
            ASSIGN
                bfProv.his-password = STRING(bfProv.Id-Prov).
            RELEASE bfProv.

            iActualizados = iActualizados + 1.

            LOG-MANAGER:WRITE-MESSAGE(
                SUBSTITUTE("  OK Id-Prov=&1 | password=&2",
                STRING(iIdProvActual), STRING(iIdProvActual))
            ).

            CATCH e AS Progress.Lang.Error:
                iOmitidos = iOmitidos + 1.
                LOG-MANAGER:WRITE-MESSAGE(
                    SUBSTITUTE("  ERROR Id-Prov=&1 | &2",
                    STRING(iIdProvActual), e:GetMessage(1)), "SYSADMIN").
            END CATCH.
        END. /* TRANSACTION */

    END. /* FOR EACH Prov */

    ASSIGN
        oTotal    = iActualizados
        oOmitidos = iOmitidos
        oMensaje  = SUBSTITUTE("Proceso completado. Actualizados: &1. Omitidos (bloqueo/error): &2.",
                    STRING(iActualizados), STRING(iOmitidos)).

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> PasswordDefaultProveedores fin &1 | &2", STRING(NOW), oMensaje)
    ).

END PROCEDURE.     
