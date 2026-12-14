# HealthcareDB setup

## Requirements

- SQL Server Database Engine. SSMS alone is not a database server.
- SQL Server 2016 Service Pack 1 or newer (the procedure scripts use `CREATE OR ALTER`).
- SSMS connected to the same SQL Server instance used by the application.
- The Windows account running IIS Express must be able to connect to that instance and access `HealthcareDB`. This can be a different Windows account from the one SSMS uses.

## Create the database and all tables

1. Start the SQL Server instance. The default application connection targets LocalDB at `(localdb)\MSSQLLocalDB`.
2. In SSMS, connect to that exact instance. If you instead use SQL Server Express, the server is commonly `localhost\SQLEXPRESS`.
3. Open `HealthcareDB_AllInOne.sql` and execute the complete script. It creates `HealthcareDB`, all 20 tables with primary keys, foreign keys, defaults, checks, performance indexes, the five starter roles, table-valued types, and the stored procedures required by the app. It is safe to rerun for existing objects.
4. In Visual Studio, open `/Account/SetupAdmin` and create the first administrator.

The 20 tables are: `Roles`, `Permissions`, `Users`, `UserRoles`, `Departments`, `Patients`, `Doctors`, `Staff`, `DoctorSchedules`, `Appointments`, `MedicalRecords`, `Medicines`, `Prescriptions`, `PrescriptionDetails`, `LabTests`, `PatientLabReports`, `Bills`, `BillDetails`, `Payments`, and `AuditLogs`.

To run separate files instead, execute `001_HealthcareDB.sql`, then `002_AuthenticationDashboardProcedures.sql`, then `003_EntityCrudProcedures.sql` in that order. For an existing database, run `004_PerformanceIndexes.sql` once to add the dashboard and patient-portal indexes without rebuilding any tables.

## Connection string

`HealthCare/Web.config` is configured for LocalDB with Windows authentication:

```xml
<add name="HealthcareDB"
     connectionString="Data Source=(LocalDB)\MSSQLLocalDB;Initial Catalog=HealthcareDB;Integrated Security=True;MultipleActiveResultSets=False;"
     providerName="System.Data.SqlClient" />
```

The server name in SSMS must match `Data Source` exactly. For SQL Server Express, set it to `localhost\SQLEXPRESS` (or the instance name shown by SSMS). For a remote SQL Server, use its host and instance name. With SQL authentication, replace `Integrated Security=True` with `User ID=...;Password=...;`; do not commit real credentials. Restart IIS Express after changing `Web.config`.

If `/Account/SetupAdmin` reports SQL Server error 4060, the server is reachable but cannot open `HealthcareDB` for the current login. Run the all-in-one script against the configured instance to create the database, and grant the Windows account running IIS Express a login and access to that database. In Visual Studio, check the IIS Express process identity if it differs from your SSMS account. For other connection errors, verify the engine is running and that the configured instance matches the one used in SSMS.
