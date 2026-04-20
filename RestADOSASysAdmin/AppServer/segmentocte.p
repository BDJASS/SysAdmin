@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : segmentocte.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Mon Nov 04 11:03:24 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttSegmentoCte BEFORE-TABLE bttSegmento
FIELD IdSegmentoCte AS INTEGER
FIELD Descr AS CHARACTER
INDEX IdxSegmentoCte IS  PRIMARY  UNIQUE  IdSegmentoCte  ASCENDING. 

DEFINE DATASET dsMovCartera FOR ttSegmentoCte.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteSegmento:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdSegmento AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST SegmentoCte WHERE SegmentoCte.Id-SegmentoCte = IdSegmento EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE SegmentoCte THEN DO:
        DELETE SegmentoCte.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetSegmento:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdSegmento AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttSegmentoCte.

  EMPTY TEMP-TABLE ttSegmentoCte.
  FOR EACH SegmentoCte WHERE (IF IdSegmento <> 0 AND IdSegmento <> ? THEN SegmentoCte.Id-SegmentoCte = IdSegmento ELSE TRUE) NO-LOCK BY SegmentoCte.Id-SegmentoCte:
    CREATE ttSegmentoCte.    
    BUFFER-COPY SegmentoCte TO ttSegmentoCte.
    ASSIGN ttSegmentoCte.IdSegmentoCte = SegmentoCte.Id-SegmentoCte.
    RELEASE ttSegmentoCte.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostSegmento:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttSegmentoCte.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfSegmentoCte FOR SegmentoCte.
    FIND FIRST ttSegmentoCte EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttSegmentoCte THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfSegmentoCte WHERE bfSegmentoCte.Id-SegmentoCte = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfSegmentoCte THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE SegmentoCte.
                BUFFER-COPY ttSegmentoCte TO SegmentoCte.
                ASSIGN 
                    SegmentoCte.Id-SegmentoCte = i.
                
           
    END.

    RELEASE SegmentoCte.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutSegmento:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttSegmentoCte.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttSegmentoCte NO-LOCK NO-ERROR.

IF AVAILABLE ttSegmentoCte THEN DO:
        FIND SegmentoCte WHERE SegmentoCte.Id-SegmentoCte = ttSegmentoCte.IdSegmentoCte EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttSegmentoCte TO SegmentoCte.
        ASSIGN 
            SegmentoCte.Id-SegmentoCte = ttSegmentoCte.IdSegmentoCte.
            
    END.
    
    RELEASE SegmentoCte. 

END PROCEDURE.

