
 /*------------------------------------------------------------------------
    File        : vendedor
    Purpose		:
    Syntax      : 
    Description :
    Author(s)   : Gilberto Cervantes
    Created     : Fri May 27 15:21:21 CDT 2016
    Notes       : 
  ----------------------------------------------------------------------*/
  
  /* ***************************  Definitions  ************************** */
  
  /* ********************  Preprocessor Definitions  ******************** */
  
  /* ***************************  Main Block  *************************** */
  
  /** Dynamically generated schema file **/
   

DEFINE TEMP-TABLE ttVendedor BEFORE-TABLE bttVendedor
FIELD Id-Vendedor AS CHARACTER LABEL "Vendedor"
FIELD TipoVen AS INTEGER INITIAL "0" LABEL "?"
FIELD id-ubivta AS CHARACTER LABEL "Ubicacion"
FIELD Iniciales AS CHARACTER LABEL "Ini."
FIELD Gerente AS LOGICAL INITIAL "no" LABEL "Gerente"
FIELD Vigentes AS LOGICAL INITIAL "no" LABEL "?"
FIELD Activo AS LOGICAL INITIAL "yes" LABEL "?"
FIELD PC AS LOGICAL INITIAL "no" LABEL "?"
FIELD QName AS CHARACTER LABEL "?"
FIELD porc-com AS DECIMAL INITIAL "0" LABEL "% Comision"
FIELD fec-porc AS DATE INITIAL "?" LABEL "Fecha %Com"
FIELD IdVendedor AS CHARACTER LABEL "Vendedor"
FIELD porcCom AS DECIMAL INITIAL "0" LABEL "% Comision"
FIELD NomVendedor AS CHARACTER INITIAL "" LABEL "Nombre Vendedor"
FIELD IdUbiVta AS CHARACTER LABEL "Ubicacion"
FIELD IdAlmPrior AS CHARACTER LABEL "Almacen Prioritario"
INDEX idx-iniciales  Iniciales  ASCENDING 
INDEX idx-vend IS  PRIMARY  UNIQUE  Id-Vendedor  ASCENDING . 


DEFINE DATASET dsVendedor FOR ttVendedor.