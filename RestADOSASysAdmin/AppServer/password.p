@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : password.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : Alex
    Created     : Thu Oct 03 17:25:18 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE ActPassword:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER ipUser AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER ipPassword AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER opMensaje AS CHARACTER NO-UNDO.
    
    DO TRANSACTION:
        FIND LAST Usuario WHERE Usuario.Id-User = ipUser EXCLUSIVE-LOCK NO-ERROR.
        IF AVAILABLE Usuario THEN DO:
            ASSIGN Usuario.his-password = ipPassword.
        END.
        ELSE DO:
            opMensaje = "No se encontró usuario " + ipUser.
            RETURN.
        END.
        
        FOR EACH PersAlm WHERE PersAlm.Iniciales = ipUser EXCLUSIVE-LOCK:
            ASSIGN PersAlm.Password = ipPassword.
        END.
        
        FOR EACH PassWord WHERE PassWord.Usuario = ipUser EXCLUSIVE-LOCK:
            ASSIGN PassWord.PassWord = ipPassword.
        END.
      
        FOR EACH AutorizaPV WHERE AutorizaPV.Id-User = ipUser EXCLUSIVE-LOCK:
            ASSIGN AutorizaPV.Passw = ipPassword.
        END.
    END.
    RELEASE Usuario.
    RELEASE Password.
    RELEASE PersAlm.
    RELEASE AutorizaPV.
    
END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE BuscaUsr:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER vCorreo AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER vUser AS CHARACTER NO-UNDO.
    
    FIND LAST Usuario WHERE Usuario.e-Mail = vCorreo NO-LOCK NO-ERROR.
    IF AVAILABLE Usuario THEN 
        ASSIGN vUser = Usuario.Id-User.
        
END PROCEDURE.

