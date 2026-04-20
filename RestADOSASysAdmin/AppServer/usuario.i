
/*------------------------------------------------------------------------
    File        : usuario.i
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Fri Nov 08 08:42:12 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */


/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */

DEFINE TEMP-TABLE ttUsuario BEFORE-TABLE bttUsuario
    FIELD IdUser AS CHARACTER
    FIELD NomUsuario AS CHARACTER 
    FIELD IdCaja AS CHARACTER 
    FIELD IdUbicacion AS CHARACTER 
    FIELD TipoUsuario AS CHARACTER 
    FIELD hisPassword AS CHARACTER 
    FIELD IdFuncion AS CHARACTER 
    FIELD Sistemas AS LOGICAL INITIAL "no" 
    FIELD Facultado AS LOGICAL INITIAL "no" 
    FIELD Foraneo AS LOGICAL INITIAL "no" 
    FIELD Clave AS INTEGER INITIAL "0" 
    FIELD Nivel AS INTEGER INITIAL "0" 
    FIELD Firma AS CHARACTER 
    FIELD Depto AS CHARACTER 
    FIELD DeptoDes AS CHARACTER
    FIELD Telefono AS CHARACTER 
    FIELD NumMenu AS INTEGER INITIAL "0" 
    FIELD IdSup AS INTEGER INITIAL "0" 
    FIELD IdCajero AS INTEGER INITIAL "0" 
    FIELD IdUbivta AS CHARACTER 
    FIELD Email AS CHARACTER 
    FIELD Email2 AS CHARACTER 
    FIELD IdSeguro AS CHARACTER 
    FIELD IdVendedor AS CHARACTER 
    FIELD FUG AS LOGICAL INITIAL "YES"    
    FIELD IdModulo AS INTEGER
    FIELD ModuloDes AS CHARACTER
    FIELD IdRol AS INTEGER
    FIELD RolDes AS CHARACTER
    FIELD IdClaseCte AS INTEGER
    FIELD ClaseCteDes AS CHARACTER
    FIELD FecReg AS DATE
    INDEX Idx-Clave IS  UNIQUE  Clave  ASCENDING 
    INDEX idx-menuser  NumMenu  ASCENDING  IdUser  ASCENDING 
    INDEX idx-user-pas IS  PRIMARY  UNIQUE  IdUser  ASCENDING  hispassword  ASCENDING. 


DEFINE DATASET dsUsuario FOR ttUsuario.
