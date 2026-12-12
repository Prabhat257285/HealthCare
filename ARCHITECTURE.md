# Healthcare Management System architecture

## Target solution

The current repository is a single ASP.NET MVC 5 web application. The intended production solution is split into the projects below; this first implementation keeps the web host in `HealthCare` so it remains openable and runnable while the modules are added incrementally.

```text
HealthcareManagement.sln
|-- HealthcareManagement.UI          ASP.NET MVC 5 / Razor / Bootstrap
|-- HealthcareManagement.API         ASP.NET Web API 2 host and HTTP contracts
|-- HealthcareManagement.BAL         Application services and validation
|-- HealthcareManagement.DAL         ADO.NET repositories / stored procedures
|-- HealthcareManagement.Models      DTOs, view models, domain models
|-- HealthcareManagement.Common      hashing, errors, logging, shared utilities
|-- HealthcareManagement.Database    ordered SQL scripts and deployment notes
`-- HealthcareManagement.Tests       unit and integration tests (later phase)
```

## Layer rules

`UI` and `API` depend on `BAL` and `Models`; `BAL` depends on `DAL` abstractions and `Models`; `DAL` depends on `Models` and `Common`. `Database` is deployed separately through SSMS/sqlcmd. Use constructor injection at host composition roots. Repositories call only parameterized stored procedures through ADO.NET. Controllers do HTTP/model binding and delegate business rules to services. Views consume view models only. No Entity Framework or ASP.NET Core packages are used.

## Initial ER diagram

```mermaid
erDiagram
  Roles ||--o{ UserRoles : grants
  Users ||--o{ UserRoles : assigned
  Users ||--o| Patients : profile
  Users ||--o| Doctors : profile
  Users ||--o| Staff : profile
  Departments ||--o{ Doctors : contains
  Departments ||--o{ Staff : contains
  Doctors ||--o{ DoctorSchedules : schedules
  Patients ||--o{ Appointments : books
  Doctors ||--o{ Appointments : attendsco
  Appointments ||--o| MedicalRecords : documents
  Patients ||--o{ MedicalRecords : owns
  MedicalRecords ||--o{ Prescriptions : creates
  Prescriptions ||--o{ PrescriptionDetails : includes
  Medicines ||--o{ PrescriptionDetails : prescribed
  Patients ||--o{ PatientLabReports : receives
  LabTests ||--o{ PatientLabReports : identifies
  Patients ||--o{ Bills : billed
  Bills ||--o{ BillDetails : itemizes
  Bills ||--o{ Payments : paid_by
  Users ||--o{ AuditLogs : generates
  Roles ||--o{ UserRoles : assigned_role
  Roles ||--o{ Permissions : defines
```

The schema is normalized around users, role assignments, clinical records, billing headers/details, and lookup/catalog entities. Clinical and financial rows are retained; operational deletion is soft deletion/status change.

## Development roadmap

1. Database schema, seed roles, stored procedures, connection configuration.
2. Secure authentication, session lifecycle, authorization, audit events, admin dashboard.
3. Departments, staff, doctors and schedules.
4. Patient registration, profiles and search.
5. Appointment booking, availability and notifications.
6. Medical records, lab reports and secure document uploads.
7. Prescriptions and medicine catalog.
8. Billing, payments and printable invoices.
9. Web API 2 endpoints, role authorization and Postman collection.
10. Reports/export, integration/unit testing, hardening and IIS deployment guide.

Each phase adds its schema/procedures first, then models, repository, service, MVC/API endpoints, and UI.

## First phase files

`Database/001_HealthcareDB.sql` creates the full requested initial schema and seed roles. `Database/002_AuthenticationDashboardProcedures.sql` adds the first stored procedures. MVC code stays in `HealthCare` under `Models`, `DAL`, `BAL`, and `Controllers`; these are clear migration boundaries into the named projects when the solution is split.

## Running the first phase

Run both SQL scripts in SSMS in order using an account allowed to create `HealthcareDB`. Update the `HealthcareDB` connection string in `HealthCare/Web.config` for your SQL Server. Build with Visual Studio 2022 targeting .NET Framework 4.8, then launch with IIS Express. Create the first administrator using the one-time setup action; remove/disable that action after initialization.

This is a phased implementation: later modules in the roadmap are not represented as completed functionality yet.
