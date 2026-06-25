@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : canalventa.p
    Purpose     : Catalogo del Canal de Venta

    Syntax      : Creado por ticket 2353

    Description : Devuelve el catalogo de Canales de Venta. Lee el valor
                  parametrizado en adosa.URL con Parametro = "Catalogo-Canal-Venta"
                  (ej: "B2B,B2C,TIENDA,CALLCENTER") y separa por comas.
                  Si no encuentra la parametrizacion o viene vacia, usa un
                  valor por defecto.

    Author(s)   : sis10
    Created     : Sun Jun 15 2026
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttCanalVenta BEFORE-TABLE bttCanalVenta
FIELD Canal AS CHARACTER.

DEFINE DATASET dsCanalVenta FOR ttCanalVenta.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetCanalVenta:
/*------------------------------------------------------------------------------
 Purpose: Construye el catalogo de Canales de Venta a partir del parametro
          "Catalogo-Canal-Venta". Si no existe o esta vacio, usa el valor
          por defecto "B2B,B2C,TIENDA,CALLCENTER".
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT  PARAMETER Canal     AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER IdError   AS LOGICAL   NO-UNDO.
DEFINE OUTPUT PARAMETER Respuesta AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttCanalVenta.

    DEFINE VARIABLE cValor   AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cDefault AS CHARACTER NO-UNDO INITIAL "B2B,B2C,TIENDA,CALLCENTER".
    DEFINE VARIABLE cEntry   AS CHARACTER NO-UNDO.
    DEFINE VARIABLE i        AS INTEGER   NO-UNDO.

    EMPTY TEMP-TABLE ttCanalVenta.

    /* 1 - Buscar primero en la parametrizacion */
    FIND FIRST adosa.URL WHERE adosa.URL.Parametro = "Catalogo-Canal-Venta" NO-LOCK NO-ERROR.

    /* 2 - Si existe y trae valor, usarlo; si no, tomar el default */
    IF AVAILABLE adosa.URL AND TRIM(adosa.URL.Valor) <> "" AND adosa.URL.Valor <> ? THEN
        cValor = adosa.URL.Valor.
    ELSE
        cValor = cDefault.

    /* 3 - Separar por comas y poblar la temp-table */
    DO i = 1 TO NUM-ENTRIES(cValor):
        cEntry = TRIM(ENTRY(i, cValor)).
        IF cEntry = "" THEN NEXT.

        /* Filtro opcional por canal */
        IF Canal <> "" AND Canal <> ? AND cEntry <> Canal THEN NEXT.

        CREATE ttCanalVenta.
        ASSIGN
            ttCanalVenta.Canal   = cEntry.
        RELEASE ttCanalVenta.
    END.

    ASSIGN
        IdError   = FALSE
        Respuesta = "OK".
    RETURN.

    CATCH e AS Progress.Lang.Error:
        ASSIGN
            IdError   = TRUE
            Respuesta = "Error: " + e:GetMessage(1).
    END CATCH.

END PROCEDURE.   