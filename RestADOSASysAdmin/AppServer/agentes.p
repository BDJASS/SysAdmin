@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : agentes.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Sat Mar 15 13:41:54 CST 2025
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttAgente
FIELD IdAgente AS CHARACTER
FIELD Iniciales AS CHARACTER
FIELD NomAgente AS CHARACTER.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetAgentes:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdVendedor AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttAgente.

  EMPTY TEMP-TABLE ttAgente.
  FOR EACH Vendedor WHERE Vendedor.Activo = TRUE AND Vendedor.TipoVen = 3 AND (IF IdVendedor <> "" AND IdVendedor <> ? THEN Vendedor.Id-Vendedor = IdVendedor ELSE TRUE) NO-LOCK:
  
    CREATE ttAgente.
    
    ASSIGN ttAgente.IdAgente = Vendedor.Id-Vendedor
           ttAgente.Iniciales = Vendedor.Iniciales.
           
    FIND Empleado WHERE empleado.Iniciales = Vendedor.Iniciales NO-LOCK NO-ERROR.
    IF AVAILABLE Empleado THEN ttAgente.NomAgente = empleado.Nombre.    
    
    RELEASE ttAgente.
  END.

END PROCEDURE.

