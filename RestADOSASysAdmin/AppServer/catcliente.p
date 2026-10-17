@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : catcliente.p
    Purpose     : Catalogo de Clientes

    Syntax      :

    Description : GET de clientes (Id-Cliente, RazonSocial, Activo)
                  para uso como catalogo

    Author(s)   : sis10
    Created     : Mon Jul 06 2026
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttCliente BEFORE-TABLE bttCliente
FIELD IdCliente AS INTEGER
FIELD RazonSocial AS CHARACTER
FIELD Activo AS LOGICAL
INDEX IdxCliente IS  PRIMARY  UNIQUE  IdCliente  ASCENDING.

DEFINE DATASET dsCliente FOR ttCliente.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetCliente:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT  PARAMETER IdCliente AS INTEGER   NO-UNDO.
DEFINE OUTPUT PARAMETER IdError   AS LOGICAL   NO-UNDO.
DEFINE OUTPUT PARAMETER Respuesta AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttCliente.

  EMPTY TEMP-TABLE ttCliente.
  FOR EACH Cliente WHERE Cliente.Activo
      AND (IF IdCliente <> 0 AND IdCliente <> ? THEN Cliente.Id-Cliente = IdCliente ELSE TRUE) NO-LOCK BY Cliente.RazonSocial:
    CREATE ttCliente.   
    ASSIGN
        ttCliente.IdCliente   = Cliente.Id-Cliente
        ttCliente.RazonSocial = Cliente.RazonSocial
        ttCliente.Activo      = Cliente.Activo.
    RELEASE ttCliente.
  END.

  IF IdCliente <> 0 AND IdCliente <> ? AND NOT CAN-FIND(FIRST ttCliente) THEN DO:
      ASSIGN
          IdError   = TRUE
          Respuesta = "Cliente no existe: " + STRING(IdCliente).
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
