@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : vendedor_p.p
    Purpose     : REST API - Consulta de Vendedores
    Description : Devuelve vendedores activos filtrando por clave
                  (Id-Vendedor, exacto o por coincidencia) o por nombre del
                  empleado (NomVendedor). Complementa cada registro con el
                  nombre del empleado y el almacen prioritario de su ubicacion.
    Author(s)   : sis10
    Created     : Fri May 27 15:24:45 CDT 2016
    Notes       :

    Procedure   : leeVendedor

    Parametros de entrada:
      Id-Vendedor CHARACTER - Clave del vendedor (exacta; o patron si
                              NomVendedor = "*MATCHES*")
      NomVendedor CHARACTER - Nombre del empleado a buscar, o el literal
                              "*MATCHES*" para buscar Id-Vendedor por
                              coincidencia

    Salida      : IdError, Respuesta, TABLE ttVendedor
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */

/* Temp-table de salida (definida en el programa, solo columnas del front;
   se eliminan los campos duplicados con guion del esquema base). */
DEFINE TEMP-TABLE ttVendedor NO-UNDO
    FIELD IdVendedor  AS CHARACTER LABEL "Vendedor"
    FIELD Iniciales   AS CHARACTER LABEL "Iniciales"
    FIELD NomVendedor AS CHARACTER LABEL "Nombre Vendedor"
    FIELD TipoVen     AS INTEGER   LABEL "Tipo"
    FIELD IdUbiVta    AS CHARACTER LABEL "Ubicacion"
    FIELD IdAlmPrior  AS CHARACTER LABEL "Almacen Prioritario"
    FIELD porcCom     AS DECIMAL   LABEL "% Comision"
    FIELD FecPorc     AS DATE      LABEL "Fecha %Com"
    FIELD Gerente     AS LOGICAL   LABEL "Gerente"
    FIELD Activo      AS LOGICAL   LABEL "Activo"
    INDEX idx-vend IS PRIMARY UNIQUE IdVendedor.

/* ***************************  Main Block  *************************** */

/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE leeVendedor:
/*------------------------------------------------------------------------------
 Purpose: Consulta de vendedores activos.
 Notes:
------------------------------------------------------------------------------*/
  DEFINE INPUT  PARAMETER Id-Vendedor AS CHARACTER NO-UNDO.
  DEFINE INPUT  PARAMETER NomVendedor AS CHARACTER NO-UNDO.
  DEFINE OUTPUT PARAMETER IdError     AS LOGICAL   NO-UNDO.
  DEFINE OUTPUT PARAMETER Respuesta   AS CHARACTER NO-UNDO.
  DEFINE OUTPUT PARAMETER TABLE FOR ttVendedor.

  DEFINE VARIABLE iNumVendedor AS INTEGER NO-UNDO.

  EMPTY TEMP-TABLE ttVendedor.

  /* ── Validacion de entrada ──────────────────────────────────────── */
  iNumVendedor = INTEGER(Id-Vendedor) NO-ERROR.
  IF ERROR-STATUS:ERROR THEN DO:
      ASSIGN IdError   = TRUE
             Respuesta = "Numero de vendedor invalido.".
      RETURN.
  END.

  IF iNumVendedor > 0 THEN
  DO:
    IF NomVendedor = "*MATCHES*" THEN
    DO:
      FOR EACH Vendedor WHERE STRING(Vendedor.Id-Vendedor) MATCHES "*" + Id-Vendedor + "*" AND Vendedor.Activo NO-LOCK:
        RUN AgregaVendedor.
      END.
    END.
    ELSE
    DO:
      FOR EACH Vendedor WHERE Vendedor.Id-Vendedor = Id-Vendedor AND Vendedor.Activo NO-LOCK:
        RUN AgregaVendedor.
      END.
    END.
  END.
  ELSE
  DO:
    IF NomVendedor <> ? AND NomVendedor <> "" THEN
    DO:
      FOR EACH Empleado WHERE Empleado.Activo AND Empleado.Nombre MATCHES "*" + NomVendedor + "*" NO-LOCK:
        FIND FIRST Vendedor WHERE Vendedor.Iniciales = Empleado.Iniciales AND Vendedor.Activo NO-LOCK NO-ERROR.
        IF AVAILABLE Vendedor THEN
        DO:
          FIND FIRST ttVendedor WHERE ttVendedor.IdVendedor = Vendedor.Id-Vendedor NO-LOCK NO-ERROR.
          IF NOT AVAILABLE ttVendedor THEN RUN AgregaVendedor.
        END.
      END.
    END.
  END.

  /* ── Complementar nombre del empleado y almacen prioritario ───────── */
  FOR EACH ttVendedor EXCLUSIVE-LOCK:
    FIND FIRST Empleado WHERE Empleado.Iniciales = ttVendedor.Iniciales NO-LOCK NO-ERROR.
    IF AVAILABLE Empleado THEN ASSIGN ttVendedor.NomVendedor = Empleado.Nombre.

    FIND FIRST AlmPrior WHERE AlmPrior.Id-UbiVta = ttVendedor.IdUbiVta AND AlmPrior.Tipo = 1 NO-LOCK NO-ERROR.
    IF AVAILABLE AlmPrior THEN ASSIGN ttVendedor.IdAlmPrior = AlmPrior.Id-Alm.
  END.
  RELEASE ttVendedor.

  /* ── Respuesta OK ─────────────────────────────────────────────────── */
  ASSIGN IdError   = FALSE
         Respuesta = "OK".

  CATCH e AS Progress.Lang.Error:
      ASSIGN IdError   = TRUE
             Respuesta = "Error: " + e:GetMessage(1).
  END CATCH.

END PROCEDURE.

/* ════════════════════════════════════════════════════════════════════
   PROCEDURE AgregaVendedor
   Crea un renglon en ttVendedor con los datos del buffer Vendedor actual.
   ════════════════════════════════════════════════════════════════════ */
PROCEDURE AgregaVendedor PRIVATE:
  CREATE ttVendedor.
  ASSIGN ttVendedor.IdVendedor = Vendedor.Id-Vendedor
         ttVendedor.Iniciales  = Vendedor.Iniciales
         ttVendedor.TipoVen    = Vendedor.TipoVen
         ttVendedor.IdUbiVta   = Vendedor.Id-UbiVta
         ttVendedor.porcCom    = Vendedor.porc-com
         ttVendedor.FecPorc    = Vendedor.fec-porc
         ttVendedor.Gerente    = Vendedor.Gerente
         ttVendedor.Activo     = Vendedor.Activo.
  RELEASE ttVendedor.
END PROCEDURE.
