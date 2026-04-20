@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : movcartera.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Mon Nov 04 09:14:35 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttMovCartera BEFORE-TABLE bttMovCartera
FIELD IdMC AS INTEGER
FIELD Descr AS CHARACTER
FIELD Sentido AS LOGICAL
FIELD Tran AS INTEGER
FIELD TipoMC AS INTEGER
INDEX idx-mc IS  PRIMARY  UNIQUE  IdMC  ASCENDING. 

DEFINE DATASET dsMovCartera FOR ttMovCartera.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteMovCartera:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdMC AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST TabMC WHERE TabMC.Id-MC = IdMC EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE TabMC THEN DO:
        DELETE TabMC.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetMovCartera:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdMC AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttMovCartera.

  EMPTY TEMP-TABLE ttMovCartera.
  FOR EACH TabMC WHERE (IF IdMC <> 0 AND IdMC <> ? THEN TabMC.Id-MC = IdMC ELSE TRUE) NO-LOCK BY TabMC.Descr:
    CREATE ttMovCartera.    
    BUFFER-COPY TabMC TO ttMovCartera.
    ASSIGN ttMovCartera.IdMC = TabMC.Id-MC.
    RELEASE ttMovCartera.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostMovCartera:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttMovCartera.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfMovCartera FOR TabMC.
    FIND FIRST ttMovCartera EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttMovCartera THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfMovCartera WHERE bfMovCartera.Id-MC = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfMovCartera THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE TabMC.
                BUFFER-COPY ttMovCartera TO TabMC.
                ASSIGN 
                    TabMC.Id-MC = i.
                
           
    END.

    RELEASE TabMC.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutMovCartera:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttMovCartera.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttMovCartera NO-LOCK NO-ERROR.

IF AVAILABLE ttMovCartera THEN DO:
        FIND TabMC WHERE TabMC.Id-MC = ttMovCartera.IdMC EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttMovCartera TO TabMC.
        ASSIGN 
            TabMC.Id-MC = ttMovCartera.IdMC.
            
    END.
    
    RELEASE TabMC. 

END PROCEDURE.

