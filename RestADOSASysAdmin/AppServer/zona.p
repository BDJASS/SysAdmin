@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : zona.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Tue Nov 05 17:00:44 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttZona BEFORE-TABLE bttZona
FIELD IdZona AS INTEGER
FIELD Descr AS CHARACTER
FIELD Ubic AS INTEGER 
FIELD PorcIVA AS INTEGER 
INDEX idx-zona IS  PRIMARY  UNIQUE  IdZona  ASCENDING. 

DEFINE DATASET dsZona FOR ttZona.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteZona:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdZona AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST Zona WHERE Zona.Id-Zona = IdZona EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE Zona THEN DO:
        DELETE Zona.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetZona:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdZona AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttZona.

  EMPTY TEMP-TABLE ttZona.
  FOR EACH Zona WHERE (IF IdZona <> 0 AND IdZona <> ? THEN Zona.Id-Zona = IdZona ELSE TRUE) NO-LOCK BY Zona.Descr:
      
    FIND FIRST Cliente WHERE Cliente.Id-Zona = Zona.Id-Zona
                        AND Cliente.Activo   = TRUE NO-LOCK NO-ERROR.
    IF AVAILABLE Cliente THEN DO:
      CREATE ttZona.
      BUFFER-COPY Zona TO ttZona.
      ASSIGN ttZona.IdZona = Zona.Id-Zona
            ttZona.PorcIVA = Zona.Porc-IVA.
     RELEASE ttZona.
    END.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostZona:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttZona.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfZona FOR Zona.
    FIND FIRST ttZona EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttZona THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfZona WHERE bfZona.Id-Zona = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfZona THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE Zona.
                BUFFER-COPY ttZona TO Zona.
                ASSIGN 
                    Zona.Id-Zona = i
                    Zona.Porc-IVA = ttZona.PorcIVA.
           
    END.

    RELEASE Zona.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutZona:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttZona.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttZona NO-LOCK NO-ERROR.

IF AVAILABLE ttZona THEN DO:
        FIND Zona WHERE Zona.Id-Zona = ttZona.IdZona EXCLUSIVE-LOCK NO-ERROR.
        
        ASSIGN 
            Zona.Descr = ttZona.Descr
            Zona.Ubic = ttZona.Ubic
            Zona.Porc-IVA = ttZona.PorcIVA.
            
    END.
    
    RELEASE Zona. 

END PROCEDURE.

