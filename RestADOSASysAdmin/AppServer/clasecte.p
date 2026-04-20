@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : clasecte.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Thu Oct 24 16:37:18 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttClaseCte BEFORE-TABLE bttClaseCte
FIELD IdClaseCte AS INTEGER
FIELD Descr AS CHARACTER
INDEX IdxClase IS  PRIMARY  UNIQUE  IdClaseCte  ASCENDING. 

DEFINE DATASET dsClaseCte FOR ttClaseCte.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteClaseCte:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdClaseCte AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST ClaseCte WHERE ClaseCte.Id-ClaseCte = IdClaseCte EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE ClaseCte THEN DO:
        DELETE ClaseCte.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetClaseCte:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdClaseCte AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttClaseCte.


  EMPTY TEMP-TABLE ttClaseCte.
  FOR EACH ClaseCte WHERE (IF IdClaseCte <> 0 AND IdClaseCte <> ? THEN ClaseCte.Id-ClaseCte = IdClaseCte ELSE TRUE) NO-LOCK BY ClaseCte.Descr:
    CREATE ttClaseCte.
    BUFFER-COPY ClaseCte TO ttClaseCte.
    ASSIGN ttClaseCte.IdClaseCte = ClaseCte.Id-ClaseCte.
    RELEASE ttClaseCte.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostClaseCte:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttClaseCte.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfClaseCte FOR ClaseCte.
    FIND FIRST ttClaseCte EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttClaseCte THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfClaseCte WHERE bfClaseCte.Id-ClaseCte = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfClaseCte THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE ClaseCte.
                BUFFER-COPY ttClaseCte TO ClaseCte.
                ASSIGN 
                    ClaseCte.Id-ClaseCte = i.
                
           
    END.

    RELEASE ClaseCte.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutClaseCte:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttClaseCte.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttClaseCte NO-LOCK NO-ERROR.

IF AVAILABLE ttClaseCte THEN DO:
        FIND ClaseCte WHERE ClaseCte.Id-ClaseCte = ttClaseCte.IdClaseCte EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttClaseCte TO ClaseCte.
        ASSIGN 
            ClaseCte.Id-ClaseCte = ttClaseCte.IdClaseCte.
            
    END.
    
    RELEASE ClaseCte. 

END PROCEDURE.

