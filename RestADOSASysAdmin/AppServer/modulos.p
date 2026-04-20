@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : modulos.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Thu Oct 24 16:25:10 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttModulo BEFORE-TABLE bttModulo
FIELD IdModulo AS INTEGER
FIELD Descr AS CHARACTER
INDEX IdxModulo IS  PRIMARY  UNIQUE  IdModulo  ASCENDING. 

DEFINE DATASET dsModulo FOR ttModulo.

/* ***************************  Main Block  *************************** */


/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteModulos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdModulo AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST adosa.Modulo WHERE adosa.Modulo.Id-Modulo = IdModulo EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE adosa.Modulo THEN DO:
        DELETE adosa.Modulo.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetModulos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdModulo AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttModulo.

  EMPTY TEMP-TABLE ttModulo.
  FOR EACH adosa.Modulo WHERE (IF IdModulo <> 0 AND IdModulo <> ? THEN Modulo.Id-Modulo = IdModulo ELSE TRUE) NO-LOCK BY Modulo.Descr:
    CREATE ttModulo.
    BUFFER-COPY adosa.Modulo TO ttModulo.
    ASSIGN ttModulo.IdModulo = Modulo.Id-Modulo.
    RELEASE ttModulo.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostModulos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttModulo.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfModulo FOR adosa.Modulo.
    FIND FIRST ttModulo EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttModulo THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfModulo WHERE bfModulo.Id-Modulo = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfModulo THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE adosa.Modulo.
                //BUFFER-COPY ttModulo TO adosa.Modulo.
                ASSIGN 
                    adosa.Modulo.Id-Modulo = i
                    adosa.Modulo.Descr = ttModulo.Descr.
                
           
    END.

    RELEASE adosa.Modulo.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutModulos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttModulo.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttModulo NO-LOCK NO-ERROR.

IF AVAILABLE ttModulo THEN DO:
        FIND adosa.Modulo WHERE Modulo.Id-Modulo = ttModulo.IdModulo EXCLUSIVE-LOCK NO-ERROR.
        
        ASSIGN 
            Modulo.Descr = ttModulo.Descr.
            
    END.
    
    RELEASE adosa.Modulo. 

END PROCEDURE.

