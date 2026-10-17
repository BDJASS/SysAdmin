@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : catsupervisorempleado.p
    Purpose     : Catalogos de Supervisor y Empleado

    Syntax      :

    Description : GET de supervisores (Supervisor + nombre de Usuario) y
                  GET de empleados (Id-Nomina, Nombre, Iniciales, Activo)
                  para uso como catalogo en GestionUsuariosAdministracion.razor

    Author(s)   : sis10
    Created     : Tue Sep 29 2026
    Notes       : Supervisor.Iniciales = Empleado.Iniciales = Usuario.Id-User
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttSupervisor BEFORE-TABLE bttSupervisor
FIELD IdSup      AS INTEGER
FIELD Iniciales  AS CHARACTER
FIELD NomUsuario AS CHARACTER
INDEX IdxSupervisor IS PRIMARY UNIQUE IdSup ASCENDING.

DEFINE TEMP-TABLE ttEmpleado BEFORE-TABLE bttEmpleado
FIELD IdNomina  AS CHARACTER
FIELD Nombre    AS CHARACTER
FIELD Iniciales AS CHARACTER
FIELD Activo    AS LOGICAL
INDEX IdxEmpleado IS PRIMARY UNIQUE IdNomina ASCENDING.

DEFINE DATASET dsSupervisor FOR ttSupervisor.
DEFINE DATASET dsEmpleado   FOR ttEmpleado.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetSupervisor:
/*------------------------------------------------------------------------------
 Purpose: Catalogo de Supervisores (busqueda por clave, nombre o usuario)
 Notes:
------------------------------------------------------------------------------*/
DEFINE OUTPUT PARAMETER IdError   AS LOGICAL   NO-UNDO.
DEFINE OUTPUT PARAMETER Respuesta AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttSupervisor.

  EMPTY TEMP-TABLE ttSupervisor.
  FOR EACH Supervisor NO-LOCK BY Supervisor.Id-Sup:
    CREATE ttSupervisor.
    ASSIGN
        ttSupervisor.IdSup     = Supervisor.Id-Sup
        ttSupervisor.Iniciales = Supervisor.Iniciales.

    FIND FIRST Usuario WHERE Usuario.Id-User = Supervisor.Iniciales NO-LOCK NO-ERROR.
    IF AVAILABLE Usuario THEN
        ASSIGN ttSupervisor.NomUsuario = Usuario.Nom-Usuario.

    RELEASE ttSupervisor.
  END.

  ASSIGN
      IdError   = FALSE
      Respuesta = "OK".
  RETURN.

  CATCH e AS Progress.Lang.Error:
      ASSIGN
          IdError   = TRUE
          Respuesta = "Error: " + e:GetMessage(1).
  END CATCH.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetEmpleado:
/*------------------------------------------------------------------------------
 Purpose: Catalogo de Empleados (busqueda por nombre o numero de empleado)
 Notes:
------------------------------------------------------------------------------*/
DEFINE OUTPUT PARAMETER IdError   AS LOGICAL   NO-UNDO.
DEFINE OUTPUT PARAMETER Respuesta AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttEmpleado.

  EMPTY TEMP-TABLE ttEmpleado.
  FOR EACH Empleado NO-LOCK BY Empleado.Nombre:
    CREATE ttEmpleado.
    ASSIGN
        ttEmpleado.IdNomina  = Empleado.Id-Nomina
        ttEmpleado.Nombre    = Empleado.Nombre
        ttEmpleado.Iniciales = Empleado.Iniciales
        ttEmpleado.Activo    = Empleado.Activo.
    RELEASE ttEmpleado.
  END.

  ASSIGN
      IdError   = FALSE
      Respuesta = "OK".
  RETURN.

  CATCH e AS Progress.Lang.Error:
      ASSIGN
          IdError   = TRUE
          Respuesta = "Error: " + e:GetMessage(1).
  END CATCH.

END PROCEDURE.
