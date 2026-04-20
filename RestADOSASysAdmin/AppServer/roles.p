@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : roles.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Thu Oct 24 15:50:25 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */
DEFINE TEMP-TABLE ttRoles BEFORE-TABLE bttRoles
FIELD IdRol AS INTEGER
FIELD Descr AS CHARACTER
INDEX IdxRol IS  PRIMARY  UNIQUE  IdRol  ASCENDING. 

DEFINE DATASET dsRoles FOR ttRoles.


/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteRoles:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdRol AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST adosa.Roles WHERE adosa.Roles.Id-Rol = IdRol EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE adosa.Roles THEN DO:
        DELETE adosa.Roles.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetRoles:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdRol AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttRoles.

  EMPTY TEMP-TABLE ttRoles.
  FOR EACH adosa.Roles WHERE (IF IdRol <> 0 AND IdRol <> ? THEN Roles.Id-Rol = IdRol ELSE TRUE) NO-LOCK BY Roles.Descr:
    CREATE ttRoles.    
    BUFFER-COPY adosa.Roles TO ttRoles.
    ASSIGN ttRoles.IdRol = Roles.Id-Rol.
    RELEASE ttRoles.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostRoles:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttRoles.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfRoles FOR adosa.Roles.
    FIND FIRST ttRoles EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttRoles THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfRoles WHERE bfRoles.Id-Rol = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfRoles THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE adosa.Roles.
                ASSIGN 
                    adosa.Roles.Id-Rol = i
                    adosa.Roles.Descr = ttRoles.Descr.
                
           
    END.

    RELEASE adosa.Roles.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutRoles:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttRoles.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttRoles NO-LOCK NO-ERROR.

IF AVAILABLE ttRoles THEN DO:
        FIND adosa.Roles WHERE Roles.Id-Rol = ttRoles.IdRol EXCLUSIVE-LOCK NO-ERROR.
        
        ASSIGN 
            Roles.Id-Rol = ttRoles.IdRol
            Roles.Descr = ttRoles.Descr.            
    END.
    
    RELEASE adosa.Roles. 

END PROCEDURE.

