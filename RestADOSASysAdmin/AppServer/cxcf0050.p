@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : cxcf0050.p
    Purpose     : Catalogo de Rutas de Cobranza

    Syntax      :

    Description : GET de rutas (Id-Rutacob, Descr) de la tabla Ruta
                  para uso como catalogo (combos, listados y busquedas).

    Author(s)   : SIS10 - JASS
    Created     : 2026-09-01
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttRuta BEFORE-TABLE bttRuta
FIELD IdRuta      AS CHARACTER
FIELD Descripcion AS CHARACTER
INDEX IdxRuta IS  PRIMARY  UNIQUE  IdRuta  ASCENDING.

DEFINE DATASET dsRuta FOR ttRuta.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetRuta:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT  PARAMETER IdRuta    AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER IdError   AS LOGICAL   NO-UNDO.
DEFINE OUTPUT PARAMETER Respuesta AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttRuta.

  EMPTY TEMP-TABLE ttRuta.
  FOR EACH Ruta WHERE
      (IF IdRuta <> "" AND IdRuta <> ? THEN Ruta.Id-Rutacob = IdRuta ELSE TRUE)
      NO-LOCK BY Ruta.Descr:
    CREATE ttRuta.
    ASSIGN
        ttRuta.IdRuta      = Ruta.Id-Rutacob
        ttRuta.Descripcion = Ruta.Descr.
    RELEASE ttRuta.
  END.

  IF IdRuta <> "" AND IdRuta <> ? AND NOT CAN-FIND(FIRST ttRuta) THEN DO:
      ASSIGN
          IdError   = TRUE
          Respuesta = "Ruta no existe: " + IdRuta.
      RETURN.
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
