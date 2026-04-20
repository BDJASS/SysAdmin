@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : parametro.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Thu Oct 31 11:10:27 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttParametros BEFORE-TABLE bttParametros
FIELD IdURL AS INTEGER
FIELD Parametro AS CHARACTER
FIELD Descr AS CHARACTER
FIELD Valor AS CHARACTER
INDEX IdxURL IS  PRIMARY  UNIQUE  IdURL  ASCENDING. 

DEFINE DATASET dsParametros FOR ttParametros.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteParametros:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdURL AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST adosa.URL WHERE adosa.URL.Id-URL = IdURL EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE adosa.URL THEN DO:
        DELETE adosa.URL.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetParametros:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdURL AS INTEGER NO-UNDO.
DEFINE INPUT PARAMETER Parametro AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttParametros.

  EMPTY TEMP-TABLE ttParametros.
  FOR EACH adosa.URL WHERE (IF IdURL <> 0 AND IdURL <> ? THEN adosa.URL.Id-URL = IdURL ELSE TRUE) AND 
                           (IF Parametro <> "" AND Parametro <> ? THEN adosa.URL.Parametro = Parametro ELSE TRUE) NO-LOCK BY adosa.URL.Parametro:
    CREATE ttParametros.    
    BUFFER-COPY adosa.URL TO ttPArametros.
    ASSIGN ttParametros.IdURL = adosa.URL.Id-URL.
    RELEASE ttParametros.
  END.
  

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostParametros:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttParametros.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfParametros FOR adosa.URL.
    FIND FIRST ttParametros EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttParametros THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfParametros WHERE bfParametros.Id-URL = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfParametros THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE adosa.URL.
                BUFFER-COPY ttParametros TO adosa.URL.
                ASSIGN 
                    adosa.URL.Id-URL = i.
                
           
    END.

    RELEASE adosa.URL.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutParametros:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttParametros.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttParametros NO-LOCK NO-ERROR.

IF AVAILABLE ttParametros THEN DO:
        FIND adosa.URL WHERE adosa.URL.Id-URL = ttParametros.IdURL EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttParametros TO adosa.URL.
        ASSIGN 
            adosa.URL.Id-URL = ttParametros.IdURL.
            
    END.
    
    RELEASE adosa.URL. 

END PROCEDURE.

