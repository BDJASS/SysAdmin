@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : catcobrador.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis7
    Created     : Wed Dec 04 11:03:46 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

DEFINE TEMP-TABLE ttCob
    FIELD IdCobrador AS INTEGER 
    FIELD IdResp AS INTEGER 
    FIELD Iniciales AS CHARACTER 
    FIELD Nombre AS CHARACTER
    FIELD Zonas AS CHARACTER 
    FIELD IdRutacob AS CHARACTER.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE getcatalogo:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER ipCobrador LIKE Cobrador.Id-Cobrador NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttCob.

    EMPTY TEMP-TABLE ttCob.
    FOR EACH adosa.Cobrador WHERE (ipCobrador <> 0 OR ipCobrador <> ? OR adosa.Cobrador.Id-Cobrador = ipCobrador) 
                             AND Cobrador.Nombre <> "" NO-LOCK:
     
       
    FIND FIRST Cliente WHERE Cliente.Id-Cobrador = adosa.Cobrador.Id-Cobrador
                        AND Cliente.Activo   = TRUE NO-LOCK NO-ERROR.
    IF AVAILABLE Cliente THEN DO:
        
        CREATE ttCob.    
        ASSIGN ttCob.IdCobrador = Cobrador.Id-Cobrador
               ttCob.IdResp = Cobrador.Id-Resp
               ttCob.Iniciales = Cobrador.Iniciales
               ttCob.Nombre = Cobrador.Nombre
               ttCob.Zonas = Cobrador.Zonas
               ttCob.IdRutacob = Cobrador.Id-Rutacob. 
     END.    
    END.    

END PROCEDURE.

