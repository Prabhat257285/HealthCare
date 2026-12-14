/* HealthcareDB complete setup: run this file in SSMS. */
IF CONVERT(int, SERVERPROPERTY('ProductMajorVersion')) < 13 OR (CONVERT(int, SERVERPROPERTY('ProductMajorVersion')) = 13 AND CONVERT(int, SERVERPROPERTY('ProductLevel')) = 0)
BEGIN
    RAISERROR('HealthcareDB requires SQL Server 2016 SP1 or newer.', 16, 1);
    RETURN;
END;
GO

/* ===== BEGIN Database\001_HealthcareDB.sql ===== */
IF DB_ID(N'HealthcareDB') IS NULL CREATE DATABASE HealthcareDB;
GO
USE HealthcareDB;
GO

/* Re-runnable schema script: tables are created only when absent. */

IF OBJECT_ID(N'dbo.Roles',N'U') IS NULL CREATE TABLE dbo.Roles (
 RoleId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Roles PRIMARY KEY,
 Name nvarchar(50) NOT NULL CONSTRAINT UQ_Roles_Name UNIQUE,
 Description nvarchar(250) NULL,
 IsSystem bit NOT NULL CONSTRAINT DF_Roles_IsSystem DEFAULT(1),
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_Roles_CreatedAt DEFAULT(SYSUTCDATETIME())
);
IF OBJECT_ID(N'dbo.Permissions',N'U') IS NULL CREATE TABLE dbo.Permissions (
 PermissionId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Permissions PRIMARY KEY,
 RoleId int NOT NULL,
 PermissionKey nvarchar(100) NOT NULL,
 Description nvarchar(250) NULL,
 CONSTRAINT FK_Permissions_Roles FOREIGN KEY(RoleId) REFERENCES dbo.Roles(RoleId),
 CONSTRAINT UQ_Permissions_Role_Key UNIQUE(RoleId, PermissionKey)
);
IF OBJECT_ID(N'dbo.Users',N'U') IS NULL CREATE TABLE dbo.Users (
 UserId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Users PRIMARY KEY,
 Email nvarchar(256) NOT NULL,
 PasswordHash nvarchar(512) NOT NULL,
 PasswordSalt nvarchar(256) NOT NULL,
 FirstName nvarchar(100) NOT NULL,
 LastName nvarchar(100) NOT NULL,
 Phone nvarchar(30) NULL,
 IsActive bit NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT(1),
 IsLocked bit NOT NULL CONSTRAINT DF_Users_IsLocked DEFAULT(0),
 FailedLoginCount int NOT NULL CONSTRAINT DF_Users_FailedLoginCount DEFAULT(0),
 LastLoginAt datetime2(0) NULL,
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT(SYSUTCDATETIME()),
 UpdatedAt datetime2(0) NULL,
 CONSTRAINT UQ_Users_Email UNIQUE(Email),
 CONSTRAINT CK_Users_FailedLoginCount CHECK(FailedLoginCount >= 0)
);
IF OBJECT_ID(N'dbo.UserRoles',N'U') IS NULL CREATE TABLE dbo.UserRoles (
 UserId int NOT NULL, RoleId int NOT NULL,
 AssignedAt datetime2(0) NOT NULL CONSTRAINT DF_UserRoles_AssignedAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT PK_UserRoles PRIMARY KEY(UserId, RoleId),
 CONSTRAINT FK_UserRoles_Users FOREIGN KEY(UserId) REFERENCES dbo.Users(UserId),
 CONSTRAINT FK_UserRoles_Roles FOREIGN KEY(RoleId) REFERENCES dbo.Roles(RoleId)
);
IF OBJECT_ID(N'dbo.Departments',N'U') IS NULL CREATE TABLE dbo.Departments (
 DepartmentId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Departments PRIMARY KEY,
 Name nvarchar(120) NOT NULL CONSTRAINT UQ_Departments_Name UNIQUE,
 Description nvarchar(500) NULL, IsActive bit NOT NULL CONSTRAINT DF_Departments_IsActive DEFAULT(1),
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_Departments_CreatedAt DEFAULT(SYSUTCDATETIME())
);
IF OBJECT_ID(N'dbo.Patients',N'U') IS NULL CREATE TABLE dbo.Patients (
 PatientId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Patients PRIMARY KEY,
 UserId int NOT NULL CONSTRAINT UQ_Patients_User UNIQUE,
 DateOfBirth date NULL, Gender nvarchar(20) NULL, BloodGroup nvarchar(5) NULL,
 Address nvarchar(500) NULL, EmergencyContact nvarchar(150) NULL,
 Status nvarchar(20) NOT NULL CONSTRAINT DF_Patients_Status DEFAULT('Active'),
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_Patients_CreatedAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT FK_Patients_Users FOREIGN KEY(UserId) REFERENCES dbo.Users(UserId),
 CONSTRAINT CK_Patients_Status CHECK(Status IN ('Active','Inactive','Deceased'))
);
IF OBJECT_ID(N'dbo.Doctors',N'U') IS NULL CREATE TABLE dbo.Doctors (
 DoctorId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Doctors PRIMARY KEY,
 UserId int NOT NULL CONSTRAINT UQ_Doctors_User UNIQUE,
 DepartmentId int NULL, LicenseNumber nvarchar(80) NOT NULL CONSTRAINT UQ_Doctors_License UNIQUE,
 Specialization nvarchar(120) NOT NULL, ConsultationFee decimal(12,2) NOT NULL CONSTRAINT DF_Doctors_Fee DEFAULT(0),
 Biography nvarchar(1000) NULL, IsActive bit NOT NULL CONSTRAINT DF_Doctors_IsActive DEFAULT(1),
 CONSTRAINT FK_Doctors_Users FOREIGN KEY(UserId) REFERENCES dbo.Users(UserId),
 CONSTRAINT FK_Doctors_Departments FOREIGN KEY(DepartmentId) REFERENCES dbo.Departments(DepartmentId),
 CONSTRAINT CK_Doctors_Fee CHECK(ConsultationFee >= 0)
);
IF OBJECT_ID(N'dbo.Staff',N'U') IS NULL CREATE TABLE dbo.Staff (
 StaffId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Staff PRIMARY KEY,
 UserId int NOT NULL CONSTRAINT UQ_Staff_User UNIQUE, DepartmentId int NULL,
 EmployeeNumber nvarchar(40) NOT NULL CONSTRAINT UQ_Staff_EmployeeNumber UNIQUE,
 JobTitle nvarchar(100) NOT NULL, HireDate date NULL,
 Status nvarchar(20) NOT NULL CONSTRAINT DF_Staff_Status DEFAULT('Active'),
 CONSTRAINT FK_Staff_Users FOREIGN KEY(UserId) REFERENCES dbo.Users(UserId),
 CONSTRAINT FK_Staff_Departments FOREIGN KEY(DepartmentId) REFERENCES dbo.Departments(DepartmentId),
 CONSTRAINT CK_Staff_Status CHECK(Status IN ('Active','Inactive','OnLeave'))
);
IF OBJECT_ID(N'dbo.DoctorSchedules',N'U') IS NULL CREATE TABLE dbo.DoctorSchedules (
 ScheduleId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DoctorSchedules PRIMARY KEY,
 DoctorId int NOT NULL, DayOfWeek tinyint NOT NULL, StartTime time(0) NOT NULL, EndTime time(0) NOT NULL,
 SlotMinutes smallint NOT NULL CONSTRAINT DF_Schedules_Slot DEFAULT(30), IsActive bit NOT NULL CONSTRAINT DF_Schedules_Active DEFAULT(1),
 CONSTRAINT FK_Schedules_Doctors FOREIGN KEY(DoctorId) REFERENCES dbo.Doctors(DoctorId),
 CONSTRAINT CK_Schedules_Day CHECK(DayOfWeek BETWEEN 1 AND 7),
 CONSTRAINT CK_Schedules_Time CHECK(EndTime > StartTime),
 CONSTRAINT CK_Schedules_Slot CHECK(SlotMinutes BETWEEN 5 AND 240)
);
IF OBJECT_ID(N'dbo.Appointments',N'U') IS NULL CREATE TABLE dbo.Appointments (
 AppointmentId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Appointments PRIMARY KEY,
 PatientId int NOT NULL, DoctorId int NOT NULL, StartsAt datetime2(0) NOT NULL,
 EndsAt datetime2(0) NOT NULL, Status nvarchar(20) NOT NULL CONSTRAINT DF_Appointments_Status DEFAULT('Booked'),
 Reason nvarchar(500) NULL, Notes nvarchar(1000) NULL,
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_Appointments_CreatedAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT FK_Appointments_Patients FOREIGN KEY(PatientId) REFERENCES dbo.Patients(PatientId),
 CONSTRAINT FK_Appointments_Doctors FOREIGN KEY(DoctorId) REFERENCES dbo.Doctors(DoctorId),
 CONSTRAINT CK_Appointments_Time CHECK(EndsAt > StartsAt),
 CONSTRAINT CK_Appointments_Status CHECK(Status IN ('Booked','Confirmed','CheckedIn','Completed','Cancelled','NoShow'))
);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Appointments') AND name=N'IX_Appointments_StartsAt') CREATE INDEX IX_Appointments_StartsAt ON dbo.Appointments(StartsAt, Status);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Appointments') AND name=N'IX_Appointments_Doctor_StartsAt') CREATE INDEX IX_Appointments_Doctor_StartsAt ON dbo.Appointments(DoctorId, StartsAt);
IF OBJECT_ID(N'dbo.MedicalRecords',N'U') IS NULL CREATE TABLE dbo.MedicalRecords (
 MedicalRecordId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_MedicalRecords PRIMARY KEY,
 PatientId int NOT NULL, DoctorId int NOT NULL, AppointmentId int NULL,
 Diagnosis nvarchar(1000) NOT NULL, Treatment nvarchar(2000) NULL, Notes nvarchar(max) NULL,
 RecordedAt datetime2(0) NOT NULL CONSTRAINT DF_MedicalRecords_RecordedAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT FK_MedicalRecords_Patients FOREIGN KEY(PatientId) REFERENCES dbo.Patients(PatientId),
 CONSTRAINT FK_MedicalRecords_Doctors FOREIGN KEY(DoctorId) REFERENCES dbo.Doctors(DoctorId),
 CONSTRAINT FK_MedicalRecords_Appointments FOREIGN KEY(AppointmentId) REFERENCES dbo.Appointments(AppointmentId)
);
IF OBJECT_ID(N'dbo.Medicines',N'U') IS NULL CREATE TABLE dbo.Medicines (
 MedicineId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Medicines PRIMARY KEY,
 Name nvarchar(200) NOT NULL, Strength nvarchar(80) NULL, Form nvarchar(60) NULL,
 IsActive bit NOT NULL CONSTRAINT DF_Medicines_IsActive DEFAULT(1),
 CONSTRAINT UQ_Medicines_Name_Strength UNIQUE(Name, Strength)
);
IF OBJECT_ID(N'dbo.Prescriptions',N'U') IS NULL CREATE TABLE dbo.Prescriptions (
 PrescriptionId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Prescriptions PRIMARY KEY,
 MedicalRecordId int NOT NULL, Instructions nvarchar(1000) NULL,
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_Prescriptions_CreatedAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT FK_Prescriptions_MedicalRecords FOREIGN KEY(MedicalRecordId) REFERENCES dbo.MedicalRecords(MedicalRecordId)
);
IF OBJECT_ID(N'dbo.PrescriptionDetails',N'U') IS NULL CREATE TABLE dbo.PrescriptionDetails (
 PrescriptionDetailId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_PrescriptionDetails PRIMARY KEY,
 PrescriptionId int NOT NULL, MedicineId int NOT NULL, Dosage nvarchar(100) NOT NULL,
 Frequency nvarchar(100) NOT NULL, DurationDays smallint NOT NULL, Instructions nvarchar(500) NULL,
 CONSTRAINT FK_PrescriptionDetails_Prescriptions FOREIGN KEY(PrescriptionId) REFERENCES dbo.Prescriptions(PrescriptionId),
 CONSTRAINT FK_PrescriptionDetails_Medicines FOREIGN KEY(MedicineId) REFERENCES dbo.Medicines(MedicineId),
 CONSTRAINT CK_PrescriptionDetails_Duration CHECK(DurationDays > 0)
);
IF OBJECT_ID(N'dbo.LabTests',N'U') IS NULL CREATE TABLE dbo.LabTests (
 LabTestId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_LabTests PRIMARY KEY,
 Name nvarchar(160) NOT NULL CONSTRAINT UQ_LabTests_Name UNIQUE, Description nvarchar(500) NULL,
 DefaultCharge decimal(12,2) NOT NULL CONSTRAINT DF_LabTests_Charge DEFAULT(0),
 CONSTRAINT CK_LabTests_Charge CHECK(DefaultCharge >= 0)
);
IF OBJECT_ID(N'dbo.PatientLabReports',N'U') IS NULL CREATE TABLE dbo.PatientLabReports (
 PatientLabReportId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientLabReports PRIMARY KEY,
 PatientId int NOT NULL, LabTestId int NOT NULL, DoctorId int NULL, OrderedAt datetime2(0) NOT NULL CONSTRAINT DF_LabReports_Ordered DEFAULT(SYSUTCDATETIME()),
 ResultSummary nvarchar(2000) NULL, DocumentPath nvarchar(500) NULL, Status nvarchar(20) NOT NULL CONSTRAINT DF_LabReports_Status DEFAULT('Pending'),
 CONSTRAINT FK_LabReports_Patients FOREIGN KEY(PatientId) REFERENCES dbo.Patients(PatientId),
 CONSTRAINT FK_LabReports_Tests FOREIGN KEY(LabTestId) REFERENCES dbo.LabTests(LabTestId),
 CONSTRAINT FK_LabReports_Doctors FOREIGN KEY(DoctorId) REFERENCES dbo.Doctors(DoctorId),
 CONSTRAINT CK_LabReports_Status CHECK(Status IN ('Pending','InProgress','Completed','Cancelled'))
);
IF OBJECT_ID(N'dbo.Bills',N'U') IS NULL CREATE TABLE dbo.Bills (
 BillId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Bills PRIMARY KEY,
 PatientId int NOT NULL, BillNumber nvarchar(30) NOT NULL CONSTRAINT UQ_Bills_Number UNIQUE,
 IssuedAt datetime2(0) NOT NULL CONSTRAINT DF_Bills_IssuedAt DEFAULT(SYSUTCDATETIME()), DueAt date NULL,
 Status nvarchar(20) NOT NULL CONSTRAINT DF_Bills_Status DEFAULT('Pending'),
 CONSTRAINT FK_Bills_Patients FOREIGN KEY(PatientId) REFERENCES dbo.Patients(PatientId),
 CONSTRAINT CK_Bills_Status CHECK(Status IN ('Pending','PartiallyPaid','Paid','Void'))
);
IF OBJECT_ID(N'dbo.BillDetails',N'U') IS NULL CREATE TABLE dbo.BillDetails (
 BillDetailId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_BillDetails PRIMARY KEY,
 BillId int NOT NULL, Description nvarchar(250) NOT NULL, Quantity decimal(10,2) NOT NULL,
 UnitPrice decimal(12,2) NOT NULL,
 CONSTRAINT FK_BillDetails_Bills FOREIGN KEY(BillId) REFERENCES dbo.Bills(BillId),
 CONSTRAINT CK_BillDetails_Amounts CHECK(Quantity > 0 AND UnitPrice >= 0)
);
IF OBJECT_ID(N'dbo.Payments',N'U') IS NULL CREATE TABLE dbo.Payments (
 PaymentId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Payments PRIMARY KEY,
 BillId int NOT NULL, Amount decimal(12,2) NOT NULL, Method nvarchar(30) NOT NULL,
 TransactionReference nvarchar(100) NULL, PaidAt datetime2(0) NOT NULL CONSTRAINT DF_Payments_PaidAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT FK_Payments_Bills FOREIGN KEY(BillId) REFERENCES dbo.Bills(BillId),
 CONSTRAINT CK_Payments_Amount CHECK(Amount > 0)
);
IF OBJECT_ID(N'dbo.AuditLogs',N'U') IS NULL CREATE TABLE dbo.AuditLogs (
 AuditLogId bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_AuditLogs PRIMARY KEY,
 UserId int NULL, Action nvarchar(100) NOT NULL, EntityName nvarchar(100) NULL, EntityId nvarchar(80) NULL,
 Details nvarchar(2000) NULL, IpAddress varchar(45) NULL,
 CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_AuditLogs_CreatedAt DEFAULT(SYSUTCDATETIME()),
 CONSTRAINT FK_AuditLogs_Users FOREIGN KEY(UserId) REFERENCES dbo.Users(UserId)
);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Patients') AND name=N'IX_Patients_Status_UserId') CREATE INDEX IX_Patients_Status_UserId ON dbo.Patients(Status,UserId);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Doctors') AND name=N'IX_Doctors_IsActive_UserId') CREATE INDEX IX_Doctors_IsActive_UserId ON dbo.Doctors(IsActive,UserId);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Bills') AND name=N'IX_Bills_Status_PatientId') CREATE INDEX IX_Bills_Status_PatientId ON dbo.Bills(Status,PatientId) INCLUDE(DueAt,IssuedAt);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Payments') AND name=N'IX_Payments_PaidAt_Amount') CREATE INDEX IX_Payments_PaidAt_Amount ON dbo.Payments(PaidAt) INCLUDE(Amount);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Payments') AND name=N'IX_Payments_BillId_Amount') CREATE INDEX IX_Payments_BillId_Amount ON dbo.Payments(BillId) INCLUDE(Amount);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.BillDetails') AND name=N'IX_BillDetails_BillId_Amounts') CREATE INDEX IX_BillDetails_BillId_Amounts ON dbo.BillDetails(BillId) INCLUDE(Quantity,UnitPrice);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Appointments') AND name=N'IX_Appointments_Patient_StartsAt') CREATE INDEX IX_Appointments_Patient_StartsAt ON dbo.Appointments(PatientId,StartsAt DESC) INCLUDE(DoctorId,EndsAt,Status);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.MedicalRecords') AND name=N'IX_MedicalRecords_Patient_RecordedAt') CREATE INDEX IX_MedicalRecords_Patient_RecordedAt ON dbo.MedicalRecords(PatientId,RecordedAt DESC) INCLUDE(DoctorId);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.PatientLabReports') AND name=N'IX_PatientLabReports_Patient_OrderedAt') CREATE INDEX IX_PatientLabReports_Patient_OrderedAt ON dbo.PatientLabReports(PatientId,OrderedAt DESC) INCLUDE(LabTestId,Status);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Prescriptions') AND name=N'IX_Prescriptions_Record_CreatedAt') CREATE INDEX IX_Prescriptions_Record_CreatedAt ON dbo.Prescriptions(MedicalRecordId,CreatedAt DESC);
GO
IF NOT EXISTS(SELECT 1 FROM dbo.Roles) INSERT dbo.Roles(Name,Description) VALUES
 ('Admin','System administrator'),('Doctor','Clinical practitioner'),('Patient','Patient portal user'),('Receptionist','Front desk operations'),('Staff','Hospital staff');
GO

/* ===== END Database\001_HealthcareDB.sql ===== */
GO

/* ===== BEGIN Database\002_AuthenticationDashboardProcedures.sql ===== */
USE HealthcareDB;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_Create
 @Email nvarchar(256), @PasswordHash nvarchar(512), @PasswordSalt nvarchar(256),
 @FirstName nvarchar(100), @LastName nvarchar(100), @Phone nvarchar(30)=NULL, @RoleName nvarchar(50)
AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRANSACTION;
 INSERT dbo.Users(Email,PasswordHash,PasswordSalt,FirstName,LastName,Phone)
 VALUES(LOWER(LTRIM(RTRIM(@Email))),@PasswordHash,@PasswordSalt,@FirstName,@LastName,@Phone);
 DECLARE @UserId int=SCOPE_IDENTITY();
 INSERT dbo.UserRoles(UserId,RoleId) SELECT @UserId,RoleId FROM dbo.Roles WHERE Name=@RoleName;
 IF @@ROWCOUNT=0 THROW 50001, 'Specified role does not exist.', 1;
 COMMIT;
 SELECT @UserId AS UserId;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_GetForLogin @Email nvarchar(256)
AS
BEGIN
 SET NOCOUNT ON;
 SELECT u.UserId,u.Email,u.PasswordHash,u.PasswordSalt,u.FirstName,u.LastName,u.IsActive,u.IsLocked,u.FailedLoginCount,
        r.Name AS RoleName
 FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId=u.UserId LEFT JOIN dbo.Roles r ON r.RoleId=ur.RoleId
 WHERE u.Email=LOWER(LTRIM(RTRIM(@Email)));
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_RecordLogin @UserId int, @Succeeded bit
AS
BEGIN
 SET NOCOUNT ON;
 IF @Succeeded=1 UPDATE dbo.Users SET FailedLoginCount=0,LastLoginAt=SYSUTCDATETIME() WHERE UserId=@UserId;
 ELSE UPDATE dbo.Users SET FailedLoginCount=FailedLoginCount+1,IsLocked=CASE WHEN FailedLoginCount+1>=10 THEN 1 ELSE IsLocked END WHERE UserId=@UserId;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_FindOrCreateGooglePatient @Email nvarchar(256), @FirstName nvarchar(100), @LastName nvarchar(100)
AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 DECLARE @UserId int;
 BEGIN TRANSACTION;
 SELECT @UserId=UserId FROM dbo.Users WITH (UPDLOCK,HOLDLOCK) WHERE Email=LOWER(LTRIM(RTRIM(@Email)));
 IF @UserId IS NULL
 BEGIN
  INSERT dbo.Users(Email,PasswordHash,PasswordSalt,FirstName,LastName)
  VALUES(LOWER(LTRIM(RTRIM(@Email))),CONVERT(varchar(64),HASHBYTES('SHA2_256',CONVERT(varchar(36),NEWID())),2),CONVERT(varchar(36),NEWID()),@FirstName,@LastName);
  SET @UserId=SCOPE_IDENTITY();
  INSERT dbo.UserRoles(UserId,RoleId) SELECT @UserId,RoleId FROM dbo.Roles WHERE Name='Patient';
 END;
 IF EXISTS(SELECT 1 FROM dbo.UserRoles ur JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE ur.UserId=@UserId AND r.Name='Patient')
    AND NOT EXISTS(SELECT 1 FROM dbo.Patients WHERE UserId=@UserId)
  INSERT dbo.Patients(UserId) VALUES(@UserId);
 COMMIT;
 SELECT TOP 1 u.UserId,u.Email,u.PasswordHash,u.PasswordSalt,u.FirstName,u.LastName,u.IsActive,u.IsLocked,u.FailedLoginCount,r.Name AS RoleName
 FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId=u.UserId LEFT JOIN dbo.Roles r ON r.RoleId=ur.RoleId
 WHERE u.UserId=@UserId ORDER BY CASE r.Name WHEN 'Admin' THEN 0 WHEN 'Doctor' THEN 1 WHEN 'Patient' THEN 2 ELSE 3 END;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Dashboard_GetAdminStatistics
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @Today datetime2(0)=CONVERT(date,SYSDATETIME());
 DECLARE @Tomorrow datetime2(0)=DATEADD(day,1,@Today);
 DECLARE @MonthStart datetime2(0)=DATEFROMPARTS(YEAR(@Today),MONTH(@Today),1);
 SELECT (SELECT COUNT(*) FROM dbo.Patients WHERE Status='Active') AS TotalPatients,
        (SELECT COUNT(*) FROM dbo.Doctors WHERE IsActive=1) AS TotalDoctors,
        (SELECT COUNT(*) FROM dbo.Appointments) AS TotalAppointments,
        (SELECT COUNT(*) FROM dbo.Appointments WHERE StartsAt>=@Today AND StartsAt<@Tomorrow AND Status NOT IN ('Cancelled','NoShow')) AS TodaysAppointments,
        (SELECT ISNULL(SUM(p.Amount),0) FROM dbo.Payments p WHERE p.PaidAt>=@MonthStart) AS MonthlyRevenue,
        (SELECT COUNT(*) FROM dbo.Bills WHERE Status IN ('Pending','PartiallyPaid')) AS PendingBills;

 SELECT TOP(8) a.AppointmentId,a.StartsAt,a.Status,
        CONCAT(pu.FirstName,' ',pu.LastName) AS PatientName,
        CONCAT(du.FirstName,' ',du.LastName) AS DoctorName,d.Specialization
 FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId
 JOIN dbo.Doctors d ON d.DoctorId=a.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId
 WHERE a.StartsAt>=@Today AND a.StartsAt<@Tomorrow
 ORDER BY a.StartsAt;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_AuditLogs_Insert @UserId int=NULL,@Action nvarchar(100),@EntityName nvarchar(100)=NULL,@EntityId nvarchar(80)=NULL,@Details nvarchar(2000)=NULL,@IpAddress varchar(45)=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.AuditLogs(UserId,Action,EntityName,EntityId,Details,IpAddress) VALUES(@UserId,@Action,@EntityName,@EntityId,@Details,@IpAddress); END;
GO

/* ===== END Database\002_AuthenticationDashboardProcedures.sql ===== */
GO

/* ===== BEGIN Database\003_EntityCrudProcedures.sql ===== */
/* SQL Server 2016 SP1+; execute after 001 and 002. CRUD routines use parameters and THROW. */
USE HealthcareDB;
GO
IF TYPE_ID(N'dbo.PrescriptionDetailInput') IS NULL EXEC(N'CREATE TYPE dbo.PrescriptionDetailInput AS TABLE(MedicineId int NOT NULL,Dosage nvarchar(100) NOT NULL,Frequency nvarchar(100) NOT NULL,DurationDays smallint NOT NULL,Instructions nvarchar(500) NULL)');
IF TYPE_ID(N'dbo.BillDetailInput') IS NULL EXEC(N'CREATE TYPE dbo.BillDetailInput AS TABLE(Description nvarchar(250) NOT NULL,Quantity decimal(10,2) NOT NULL,UnitPrice decimal(12,2) NOT NULL)');
GO
CREATE OR ALTER PROCEDURE dbo.usp_Roles_Create @Name nvarchar(50),@Description nvarchar(250)=NULL,@IsSystem bit=0
AS BEGIN SET NOCOUNT ON; INSERT dbo.Roles(Name,Description,IsSystem) VALUES(@Name,@Description,@IsSystem); SELECT CONVERT(int,SCOPE_IDENTITY()) AS RoleId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Roles_Update @RoleId int,@Name nvarchar(50),@Description nvarchar(250)=NULL
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Roles SET Name=@Name,Description=@Description WHERE RoleId=@RoleId; IF @@ROWCOUNT=0 THROW 51028,'Role not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Roles_Delete @RoleId int
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.UserRoles WHERE RoleId=@RoleId) OR EXISTS(SELECT 1 FROM dbo.Permissions WHERE RoleId=@RoleId) THROW 51029,'Role is assigned or has permissions and cannot be deleted.',1; DELETE dbo.Roles WHERE RoleId=@RoleId AND IsSystem=0; IF @@ROWCOUNT=0 THROW 51030,'Role not found or is a protected system role.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Roles_GetAll AS BEGIN SET NOCOUNT ON; SELECT RoleId,Name,Description,IsSystem,CreatedAt FROM dbo.Roles ORDER BY Name; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Roles_GetById @RoleId int AS BEGIN SET NOCOUNT ON; SELECT RoleId,Name,Description,IsSystem,CreatedAt FROM dbo.Roles WHERE RoleId=@RoleId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Roles_Search @SearchTerm nvarchar(50) AS BEGIN SET NOCOUNT ON; SELECT RoleId,Name,Description,IsSystem,CreatedAt FROM dbo.Roles WHERE Name LIKE N'%'+@SearchTerm+N'%' OR Description LIKE N'%'+@SearchTerm+N'%' ORDER BY Name; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Departments_Create @Name nvarchar(120),@Description nvarchar(500)=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.Departments(Name,Description) VALUES(@Name,@Description); SELECT CONVERT(int,SCOPE_IDENTITY()) AS DepartmentId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Departments_Update @DepartmentId int,@Name nvarchar(120),@Description nvarchar(500)=NULL,@IsActive bit
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Departments SET Name=@Name,Description=@Description,IsActive=@IsActive WHERE DepartmentId=@DepartmentId; IF @@ROWCOUNT=0 THROW 51001,'Department not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Departments_Delete @DepartmentId int
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.Doctors WHERE DepartmentId=@DepartmentId) OR EXISTS(SELECT 1 FROM dbo.Staff WHERE DepartmentId=@DepartmentId) THROW 51002,'Department is assigned to doctors or staff; deactivate it instead.',1; DELETE dbo.Departments WHERE DepartmentId=@DepartmentId; IF @@ROWCOUNT=0 THROW 51001,'Department not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Departments_GetAll @IncludeInactive bit=0
AS BEGIN SET NOCOUNT ON; SELECT DepartmentId,Name,Description,IsActive,CreatedAt FROM dbo.Departments WHERE @IncludeInactive=1 OR IsActive=1 ORDER BY Name; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Departments_GetById @DepartmentId int
AS BEGIN SET NOCOUNT ON; SELECT DepartmentId,Name,Description,IsActive,CreatedAt FROM dbo.Departments WHERE DepartmentId=@DepartmentId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Departments_Search @SearchTerm nvarchar(120)
AS BEGIN SET NOCOUNT ON; SELECT DepartmentId,Name,Description,IsActive,CreatedAt FROM dbo.Departments WHERE Name LIKE N'%'+@SearchTerm+N'%' OR Description LIKE N'%'+@SearchTerm+N'%' ORDER BY Name; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Users_Update @UserId int,@Email nvarchar(256),@FirstName nvarchar(100),@LastName nvarchar(100),@Phone nvarchar(30)=NULL,@IsActive bit
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Users SET Email=LOWER(LTRIM(RTRIM(@Email))),FirstName=@FirstName,LastName=@LastName,Phone=@Phone,IsActive=@IsActive,UpdatedAt=SYSUTCDATETIME() WHERE UserId=@UserId; IF @@ROWCOUNT=0 THROW 51003,'User not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_Delete @UserId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Users SET IsActive=0,UpdatedAt=SYSUTCDATETIME() WHERE UserId=@UserId; IF @@ROWCOUNT=0 THROW 51003,'User not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_GetAll @RoleName nvarchar(50)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT u.UserId,u.Email,u.FirstName,u.LastName,u.Phone,u.IsActive,u.IsLocked,u.CreatedAt,r.Name AS RoleName FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId=u.UserId LEFT JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE @RoleName IS NULL OR r.Name=@RoleName ORDER BY u.UserId OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_GetById @UserId int
AS BEGIN SET NOCOUNT ON; SELECT u.UserId,u.Email,u.FirstName,u.LastName,u.Phone,u.IsActive,u.IsLocked,u.CreatedAt,r.Name AS RoleName FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId=u.UserId LEFT JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE u.UserId=@UserId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Users_Search @SearchTerm nvarchar(256)
AS BEGIN SET NOCOUNT ON; SELECT TOP(100) u.UserId,u.Email,u.FirstName,u.LastName,u.Phone,u.IsActive,r.Name AS RoleName FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId=u.UserId LEFT JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE u.Email LIKE N'%'+@SearchTerm+N'%' OR u.FirstName LIKE N'%'+@SearchTerm+N'%' OR u.LastName LIKE N'%'+@SearchTerm+N'%' OR u.Phone LIKE N'%'+@SearchTerm+N'%' ORDER BY u.LastName,u.FirstName; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Patients_Create @UserId int,@DateOfBirth date=NULL,@Gender nvarchar(20)=NULL,@BloodGroup nvarchar(5)=NULL,@Address nvarchar(500)=NULL,@EmergencyContact nvarchar(150)=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.Patients(UserId,DateOfBirth,Gender,BloodGroup,Address,EmergencyContact) VALUES(@UserId,@DateOfBirth,@Gender,@BloodGroup,@Address,@EmergencyContact); SELECT CONVERT(int,SCOPE_IDENTITY()) AS PatientId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Patients_Update @PatientId int,@DateOfBirth date=NULL,@Gender nvarchar(20)=NULL,@BloodGroup nvarchar(5)=NULL,@Address nvarchar(500)=NULL,@EmergencyContact nvarchar(150)=NULL,@Status nvarchar(20)
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Patients SET DateOfBirth=@DateOfBirth,Gender=@Gender,BloodGroup=@BloodGroup,Address=@Address,EmergencyContact=@EmergencyContact,Status=@Status WHERE PatientId=@PatientId; IF @@ROWCOUNT=0 THROW 51005,'Patient not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Patients_Delete @PatientId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Patients SET Status='Inactive' WHERE PatientId=@PatientId; IF @@ROWCOUNT=0 THROW 51005,'Patient not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Patients_GetAll @Status nvarchar(20)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT p.PatientId,p.UserId,u.Email,u.FirstName,u.LastName,u.Phone,p.DateOfBirth,p.Gender,p.BloodGroup,p.Address,p.EmergencyContact,p.Status,p.CreatedAt FROM dbo.Patients p JOIN dbo.Users u ON u.UserId=p.UserId WHERE @Status IS NULL OR p.Status=@Status ORDER BY p.PatientId DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Patients_GetById @PatientId int
AS BEGIN SET NOCOUNT ON; SELECT p.PatientId,p.UserId,u.Email,u.FirstName,u.LastName,u.Phone,p.DateOfBirth,p.Gender,p.BloodGroup,p.Address,p.EmergencyContact,p.Status,p.CreatedAt FROM dbo.Patients p JOIN dbo.Users u ON u.UserId=p.UserId WHERE p.PatientId=@PatientId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Patients_Search @SearchTerm nvarchar(256)
AS BEGIN SET NOCOUNT ON; SELECT TOP(100) p.PatientId,p.UserId,u.Email,u.FirstName,u.LastName,u.Phone,p.DateOfBirth,p.Gender,p.BloodGroup,p.Status FROM dbo.Patients p JOIN dbo.Users u ON u.UserId=p.UserId WHERE u.FirstName LIKE N'%'+@SearchTerm+N'%' OR u.LastName LIKE N'%'+@SearchTerm+N'%' OR u.Email LIKE N'%'+@SearchTerm+N'%' OR u.Phone LIKE N'%'+@SearchTerm+N'%' ORDER BY u.LastName,u.FirstName; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Doctors_Create @UserId int,@DepartmentId int=NULL,@LicenseNumber nvarchar(80),@Specialization nvarchar(120),@ConsultationFee decimal(12,2)=0,@Biography nvarchar(1000)=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.Doctors(UserId,DepartmentId,LicenseNumber,Specialization,ConsultationFee,Biography) VALUES(@UserId,@DepartmentId,@LicenseNumber,@Specialization,@ConsultationFee,@Biography); SELECT CONVERT(int,SCOPE_IDENTITY()) AS DoctorId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Doctors_Update @DoctorId int,@DepartmentId int=NULL,@LicenseNumber nvarchar(80),@Specialization nvarchar(120),@ConsultationFee decimal(12,2),@Biography nvarchar(1000)=NULL,@IsActive bit
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Doctors SET DepartmentId=@DepartmentId,LicenseNumber=@LicenseNumber,Specialization=@Specialization,ConsultationFee=@ConsultationFee,Biography=@Biography,IsActive=@IsActive WHERE DoctorId=@DoctorId; IF @@ROWCOUNT=0 THROW 51006,'Doctor not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Doctors_Delete @DoctorId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Doctors SET IsActive=0 WHERE DoctorId=@DoctorId; IF @@ROWCOUNT=0 THROW 51006,'Doctor not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Doctors_GetAll @DepartmentId int=NULL,@IncludeInactive bit=0,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT d.DoctorId,d.UserId,u.FirstName,u.LastName,u.Email,u.Phone,d.DepartmentId,dp.Name AS DepartmentName,d.LicenseNumber,d.Specialization,d.ConsultationFee,d.Biography,d.IsActive FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Departments dp ON dp.DepartmentId=d.DepartmentId WHERE (@DepartmentId IS NULL OR d.DepartmentId=@DepartmentId) AND (@IncludeInactive=1 OR d.IsActive=1) ORDER BY u.LastName,u.FirstName OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Doctors_GetById @DoctorId int
AS BEGIN SET NOCOUNT ON; SELECT d.DoctorId,d.UserId,u.FirstName,u.LastName,u.Email,u.Phone,d.DepartmentId,dp.Name AS DepartmentName,d.LicenseNumber,d.Specialization,d.ConsultationFee,d.Biography,d.IsActive FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Departments dp ON dp.DepartmentId=d.DepartmentId WHERE d.DoctorId=@DoctorId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Doctors_Search @SearchTerm nvarchar(200)
AS BEGIN SET NOCOUNT ON; SELECT TOP(100) d.DoctorId,d.UserId,u.FirstName,u.LastName,d.Specialization,dp.Name AS DepartmentName,d.ConsultationFee,d.IsActive FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Departments dp ON dp.DepartmentId=d.DepartmentId WHERE u.FirstName LIKE N'%'+@SearchTerm+N'%' OR u.LastName LIKE N'%'+@SearchTerm+N'%' OR d.Specialization LIKE N'%'+@SearchTerm+N'%' OR dp.Name LIKE N'%'+@SearchTerm+N'%' ORDER BY u.LastName,u.FirstName; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Staff_Create @UserId int,@DepartmentId int=NULL,@EmployeeNumber nvarchar(40),@JobTitle nvarchar(100),@HireDate date=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.Staff(UserId,DepartmentId,EmployeeNumber,JobTitle,HireDate) VALUES(@UserId,@DepartmentId,@EmployeeNumber,@JobTitle,@HireDate); SELECT CONVERT(int,SCOPE_IDENTITY()) AS StaffId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_Update @StaffId int,@DepartmentId int=NULL,@EmployeeNumber nvarchar(40),@JobTitle nvarchar(100),@HireDate date=NULL,@Status nvarchar(20)
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Staff SET DepartmentId=@DepartmentId,EmployeeNumber=@EmployeeNumber,JobTitle=@JobTitle,HireDate=@HireDate,Status=@Status WHERE StaffId=@StaffId; IF @@ROWCOUNT=0 THROW 51007,'Staff member not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_Delete @StaffId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Staff SET Status='Inactive' WHERE StaffId=@StaffId; IF @@ROWCOUNT=0 THROW 51007,'Staff member not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_GetAll @DepartmentId int=NULL,@Status nvarchar(20)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT s.StaffId,s.UserId,u.FirstName,u.LastName,u.Email,u.Phone,s.DepartmentId,d.Name AS DepartmentName,s.EmployeeNumber,s.JobTitle,s.HireDate,s.Status FROM dbo.Staff s JOIN dbo.Users u ON u.UserId=s.UserId LEFT JOIN dbo.Departments d ON d.DepartmentId=s.DepartmentId WHERE (@DepartmentId IS NULL OR s.DepartmentId=@DepartmentId) AND (@Status IS NULL OR s.Status=@Status) ORDER BY s.StaffId DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_GetById @StaffId int
AS BEGIN SET NOCOUNT ON; SELECT s.StaffId,s.UserId,u.FirstName,u.LastName,u.Email,u.Phone,s.DepartmentId,d.Name AS DepartmentName,s.EmployeeNumber,s.JobTitle,s.HireDate,s.Status FROM dbo.Staff s JOIN dbo.Users u ON u.UserId=s.UserId LEFT JOIN dbo.Departments d ON d.DepartmentId=s.DepartmentId WHERE s.StaffId=@StaffId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_Search @SearchTerm nvarchar(200)
AS BEGIN SET NOCOUNT ON; SELECT TOP(100) s.StaffId,s.UserId,u.FirstName,u.LastName,s.EmployeeNumber,s.JobTitle,d.Name AS DepartmentName,s.Status FROM dbo.Staff s JOIN dbo.Users u ON u.UserId=s.UserId LEFT JOIN dbo.Departments d ON d.DepartmentId=s.DepartmentId WHERE u.FirstName LIKE N'%'+@SearchTerm+N'%' OR u.LastName LIKE N'%'+@SearchTerm+N'%' OR s.EmployeeNumber LIKE N'%'+@SearchTerm+N'%' OR s.JobTitle LIKE N'%'+@SearchTerm+N'%' ORDER BY u.LastName,u.FirstName; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_DoctorSchedules_Create @DoctorId int,@DayOfWeek tinyint,@StartTime time(0),@EndTime time(0),@SlotMinutes smallint=30
AS BEGIN SET NOCOUNT ON; INSERT dbo.DoctorSchedules(DoctorId,DayOfWeek,StartTime,EndTime,SlotMinutes) VALUES(@DoctorId,@DayOfWeek,@StartTime,@EndTime,@SlotMinutes); SELECT CONVERT(int,SCOPE_IDENTITY()) AS ScheduleId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_DoctorSchedules_Update @ScheduleId int,@DayOfWeek tinyint,@StartTime time(0),@EndTime time(0),@SlotMinutes smallint,@IsActive bit
AS BEGIN SET NOCOUNT ON; UPDATE dbo.DoctorSchedules SET DayOfWeek=@DayOfWeek,StartTime=@StartTime,EndTime=@EndTime,SlotMinutes=@SlotMinutes,IsActive=@IsActive WHERE ScheduleId=@ScheduleId; IF @@ROWCOUNT=0 THROW 51008,'Schedule not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_DoctorSchedules_Delete @ScheduleId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.DoctorSchedules SET IsActive=0 WHERE ScheduleId=@ScheduleId; IF @@ROWCOUNT=0 THROW 51008,'Schedule not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_DoctorSchedules_GetAll @DoctorId int=NULL
AS BEGIN SET NOCOUNT ON; SELECT s.ScheduleId,s.DoctorId,u.FirstName,u.LastName,s.DayOfWeek,s.StartTime,s.EndTime,s.SlotMinutes,s.IsActive FROM dbo.DoctorSchedules s JOIN dbo.Doctors d ON d.DoctorId=s.DoctorId JOIN dbo.Users u ON u.UserId=d.UserId WHERE @DoctorId IS NULL OR s.DoctorId=@DoctorId ORDER BY s.DoctorId,s.DayOfWeek,s.StartTime; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_DoctorSchedules_GetById @ScheduleId int
AS BEGIN SET NOCOUNT ON; SELECT ScheduleId,DoctorId,DayOfWeek,StartTime,EndTime,SlotMinutes,IsActive FROM dbo.DoctorSchedules WHERE ScheduleId=@ScheduleId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_DoctorSchedules_Search @DoctorId int,@DayOfWeek tinyint=NULL
AS BEGIN SET NOCOUNT ON; SELECT ScheduleId,DoctorId,DayOfWeek,StartTime,EndTime,SlotMinutes,IsActive FROM dbo.DoctorSchedules WHERE DoctorId=@DoctorId AND (@DayOfWeek IS NULL OR DayOfWeek=@DayOfWeek) ORDER BY DayOfWeek,StartTime; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Appointments_Create @PatientId int,@DoctorId int,@StartsAt datetime2(0),@EndsAt datetime2(0),@Reason nvarchar(500)=NULL
AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRANSACTION;
 IF @StartsAt<=SYSUTCDATETIME() OR @EndsAt<=@StartsAt THROW 51009,'Appointment time must be in the future and end after it starts.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Patients WHERE PatientId=@PatientId AND Status='Active') THROW 51010,'Active patient not found.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Doctors WHERE DoctorId=@DoctorId AND IsActive=1) THROW 51011,'Active doctor not found.',1;
 IF EXISTS(SELECT 1 FROM dbo.Appointments WITH(UPDLOCK,HOLDLOCK) WHERE DoctorId=@DoctorId AND Status IN ('Booked','Confirmed','CheckedIn') AND StartsAt<@EndsAt AND EndsAt>@StartsAt) THROW 51012,'Doctor already has an appointment during this time.',1;
 INSERT dbo.Appointments(PatientId,DoctorId,StartsAt,EndsAt,Reason) VALUES(@PatientId,@DoctorId,@StartsAt,@EndsAt,@Reason);
 DECLARE @AppointmentId int=CONVERT(int,SCOPE_IDENTITY()); COMMIT; SELECT @AppointmentId AS AppointmentId;
 END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK; THROW; END CATCH
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Appointments_Update @AppointmentId int,@StartsAt datetime2(0),@EndsAt datetime2(0),@Status nvarchar(20),@Reason nvarchar(500)=NULL,@Notes nvarchar(1000)=NULL
AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRANSACTION;
 DECLARE @DoctorId int; SELECT @DoctorId=DoctorId FROM dbo.Appointments WITH(UPDLOCK,HOLDLOCK) WHERE AppointmentId=@AppointmentId;
 IF @DoctorId IS NULL THROW 51013,'Appointment not found.',1;
 IF @EndsAt<=@StartsAt THROW 51014,'Appointment end must be after start.',1;
 IF @Status IN ('Booked','Confirmed','CheckedIn') AND EXISTS(SELECT 1 FROM dbo.Appointments WHERE DoctorId=@DoctorId AND AppointmentId<>@AppointmentId AND Status IN ('Booked','Confirmed','CheckedIn') AND StartsAt<@EndsAt AND EndsAt>@StartsAt) THROW 51012,'Doctor already has an appointment during this time.',1;
 UPDATE dbo.Appointments SET StartsAt=@StartsAt,EndsAt=@EndsAt,Status=@Status,Reason=@Reason,Notes=@Notes WHERE AppointmentId=@AppointmentId;
 COMMIT;
 END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK; THROW; END CATCH
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Appointments_Delete @AppointmentId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Appointments SET Status='Cancelled' WHERE AppointmentId=@AppointmentId; IF @@ROWCOUNT=0 THROW 51013,'Appointment not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Appointments_GetAll @From datetime2(0)=NULL,@To datetime2(0)=NULL,@Status nvarchar(20)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT a.AppointmentId,a.PatientId,CONCAT(pu.FirstName,' ',pu.LastName) AS PatientName,a.DoctorId,CONCAT(du.FirstName,' ',du.LastName) AS DoctorName,a.StartsAt,a.EndsAt,a.Status,a.Reason,a.Notes FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=a.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId WHERE (@From IS NULL OR a.StartsAt>=@From) AND (@To IS NULL OR a.StartsAt<@To) AND (@Status IS NULL OR a.Status=@Status) ORDER BY a.StartsAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Appointments_GetById @AppointmentId int
AS BEGIN SET NOCOUNT ON; SELECT a.AppointmentId,a.PatientId,CONCAT(pu.FirstName,' ',pu.LastName) AS PatientName,a.DoctorId,CONCAT(du.FirstName,' ',du.LastName) AS DoctorName,a.StartsAt,a.EndsAt,a.Status,a.Reason,a.Notes FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=a.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId WHERE a.AppointmentId=@AppointmentId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Appointments_Search @SearchTerm nvarchar(200),@From datetime2(0)=NULL,@To datetime2(0)=NULL
AS BEGIN SET NOCOUNT ON; SELECT TOP(200) a.AppointmentId,a.StartsAt,a.EndsAt,a.Status,CONCAT(pu.FirstName,' ',pu.LastName) AS PatientName,CONCAT(du.FirstName,' ',du.LastName) AS DoctorName FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=a.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId WHERE (@From IS NULL OR a.StartsAt>=@From) AND (@To IS NULL OR a.StartsAt<@To) AND (pu.FirstName LIKE N'%'+@SearchTerm+N'%' OR pu.LastName LIKE N'%'+@SearchTerm+N'%' OR du.FirstName LIKE N'%'+@SearchTerm+N'%' OR du.LastName LIKE N'%'+@SearchTerm+N'%' OR a.Status LIKE N'%'+@SearchTerm+N'%') ORDER BY a.StartsAt DESC; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MedicalRecords_Create @PatientId int,@DoctorId int,@AppointmentId int=NULL,@Diagnosis nvarchar(1000),@Treatment nvarchar(2000)=NULL,@Notes nvarchar(max)=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.MedicalRecords(PatientId,DoctorId,AppointmentId,Diagnosis,Treatment,Notes) VALUES(@PatientId,@DoctorId,@AppointmentId,@Diagnosis,@Treatment,@Notes); SELECT CONVERT(int,SCOPE_IDENTITY()) AS MedicalRecordId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedicalRecords_Update @MedicalRecordId int,@Diagnosis nvarchar(1000),@Treatment nvarchar(2000)=NULL,@Notes nvarchar(max)=NULL
AS BEGIN SET NOCOUNT ON; UPDATE dbo.MedicalRecords SET Diagnosis=@Diagnosis,Treatment=@Treatment,Notes=@Notes WHERE MedicalRecordId=@MedicalRecordId; IF @@ROWCOUNT=0 THROW 51015,'Medical record not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedicalRecords_Delete @MedicalRecordId int
AS BEGIN SET NOCOUNT ON; THROW 51016,'Clinical records are immutable; append a correction or amendment instead.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedicalRecords_GetAll @PatientId int=NULL,@DoctorId int=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT m.MedicalRecordId,m.PatientId,CONCAT(pu.FirstName,' ',pu.LastName) AS PatientName,m.DoctorId,CONCAT(du.FirstName,' ',du.LastName) AS DoctorName,m.AppointmentId,m.Diagnosis,m.Treatment,m.Notes,m.RecordedAt FROM dbo.MedicalRecords m JOIN dbo.Patients p ON p.PatientId=m.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=m.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId WHERE (@PatientId IS NULL OR m.PatientId=@PatientId) AND (@DoctorId IS NULL OR m.DoctorId=@DoctorId) ORDER BY m.RecordedAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedicalRecords_GetById @MedicalRecordId int
AS BEGIN SET NOCOUNT ON; SELECT m.* FROM dbo.MedicalRecords m WHERE m.MedicalRecordId=@MedicalRecordId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedicalRecords_Search @PatientId int,@SearchTerm nvarchar(500)
AS BEGIN SET NOCOUNT ON; SELECT TOP(200) MedicalRecordId,PatientId,DoctorId,AppointmentId,Diagnosis,Treatment,RecordedAt FROM dbo.MedicalRecords WHERE PatientId=@PatientId AND (Diagnosis LIKE N'%'+@SearchTerm+N'%' OR Treatment LIKE N'%'+@SearchTerm+N'%' OR Notes LIKE N'%'+@SearchTerm+N'%') ORDER BY RecordedAt DESC; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Medicines_Create @Name nvarchar(200),@Strength nvarchar(80)=NULL,@Form nvarchar(60)=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.Medicines(Name,Strength,Form) VALUES(@Name,@Strength,@Form); SELECT CONVERT(int,SCOPE_IDENTITY()) AS MedicineId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Medicines_Update @MedicineId int,@Name nvarchar(200),@Strength nvarchar(80)=NULL,@Form nvarchar(60)=NULL,@IsActive bit
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Medicines SET Name=@Name,Strength=@Strength,Form=@Form,IsActive=@IsActive WHERE MedicineId=@MedicineId; IF @@ROWCOUNT=0 THROW 51017,'Medicine not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Medicines_Delete @MedicineId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Medicines SET IsActive=0 WHERE MedicineId=@MedicineId; IF @@ROWCOUNT=0 THROW 51017,'Medicine not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Medicines_GetAll @IncludeInactive bit=0
AS BEGIN SET NOCOUNT ON; SELECT MedicineId,Name,Strength,Form,IsActive FROM dbo.Medicines WHERE @IncludeInactive=1 OR IsActive=1 ORDER BY Name,Strength; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Medicines_GetById @MedicineId int
AS BEGIN SET NOCOUNT ON; SELECT MedicineId,Name,Strength,Form,IsActive FROM dbo.Medicines WHERE MedicineId=@MedicineId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Medicines_Search @SearchTerm nvarchar(200)
AS BEGIN SET NOCOUNT ON; SELECT TOP(100) MedicineId,Name,Strength,Form,IsActive FROM dbo.Medicines WHERE Name LIKE N'%'+@SearchTerm+N'%' OR Strength LIKE N'%'+@SearchTerm+N'%' ORDER BY Name,Strength; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Prescriptions_Create @MedicalRecordId int,@Instructions nvarchar(1000)=NULL,@Details dbo.PrescriptionDetailInput READONLY
AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRANSACTION;
 INSERT dbo.Prescriptions(MedicalRecordId,Instructions) VALUES(@MedicalRecordId,@Instructions);
 DECLARE @PrescriptionId int=CONVERT(int,SCOPE_IDENTITY());
 INSERT dbo.PrescriptionDetails(PrescriptionId,MedicineId,Dosage,Frequency,DurationDays,Instructions)
 SELECT @PrescriptionId,MedicineId,Dosage,Frequency,DurationDays,Instructions FROM @Details;
 COMMIT; SELECT @PrescriptionId AS PrescriptionId;
 END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK; THROW; END CATCH
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Prescriptions_Update @PrescriptionId int,@Instructions nvarchar(1000)=NULL,@Details dbo.PrescriptionDetailInput READONLY
AS
BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; BEGIN TRY BEGIN TRANSACTION;
 IF NOT EXISTS(SELECT 1 FROM dbo.Prescriptions WHERE PrescriptionId=@PrescriptionId) THROW 51018,'Prescription not found.',1;
 UPDATE dbo.Prescriptions SET Instructions=@Instructions WHERE PrescriptionId=@PrescriptionId;
 DELETE dbo.PrescriptionDetails WHERE PrescriptionId=@PrescriptionId;
 INSERT dbo.PrescriptionDetails(PrescriptionId,MedicineId,Dosage,Frequency,DurationDays,Instructions) SELECT @PrescriptionId,MedicineId,Dosage,Frequency,DurationDays,Instructions FROM @Details;
 COMMIT; END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK; THROW; END CATCH END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Prescriptions_Delete @PrescriptionId int
AS BEGIN SET NOCOUNT ON; DELETE dbo.PrescriptionDetails WHERE PrescriptionId=@PrescriptionId; DELETE dbo.Prescriptions WHERE PrescriptionId=@PrescriptionId; IF @@ROWCOUNT=0 THROW 51018,'Prescription not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Prescriptions_GetAll @PatientId int=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT pr.PrescriptionId,pr.MedicalRecordId,m.PatientId,pr.Instructions,pr.CreatedAt FROM dbo.Prescriptions pr JOIN dbo.MedicalRecords m ON m.MedicalRecordId=pr.MedicalRecordId WHERE @PatientId IS NULL OR m.PatientId=@PatientId ORDER BY pr.CreatedAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Prescriptions_GetById @PrescriptionId int
AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.Prescriptions WHERE PrescriptionId=@PrescriptionId; SELECT pd.*,med.Name AS MedicineName,med.Strength FROM dbo.PrescriptionDetails pd JOIN dbo.Medicines med ON med.MedicineId=pd.MedicineId WHERE pd.PrescriptionId=@PrescriptionId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Prescriptions_Search @PatientId int,@SearchTerm nvarchar(200)
AS BEGIN SET NOCOUNT ON; SELECT DISTINCT pr.PrescriptionId,pr.MedicalRecordId,pr.Instructions,pr.CreatedAt FROM dbo.Prescriptions pr JOIN dbo.MedicalRecords mr ON mr.MedicalRecordId=pr.MedicalRecordId JOIN dbo.PrescriptionDetails pd ON pd.PrescriptionId=pr.PrescriptionId JOIN dbo.Medicines m ON m.MedicineId=pd.MedicineId WHERE mr.PatientId=@PatientId AND (m.Name LIKE N'%'+@SearchTerm+N'%' OR pr.Instructions LIKE N'%'+@SearchTerm+N'%') ORDER BY pr.CreatedAt DESC; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PrescriptionDetails_GetAll @PrescriptionId int=NULL AS BEGIN SET NOCOUNT ON; SELECT d.*,m.Name AS MedicineName,m.Strength FROM dbo.PrescriptionDetails d JOIN dbo.Medicines m ON m.MedicineId=d.MedicineId WHERE @PrescriptionId IS NULL OR d.PrescriptionId=@PrescriptionId ORDER BY d.PrescriptionId,d.PrescriptionDetailId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PrescriptionDetails_GetById @PrescriptionDetailId int AS BEGIN SET NOCOUNT ON; SELECT d.*,m.Name AS MedicineName,m.Strength FROM dbo.PrescriptionDetails d JOIN dbo.Medicines m ON m.MedicineId=d.MedicineId WHERE d.PrescriptionDetailId=@PrescriptionDetailId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PrescriptionDetails_Search @PrescriptionId int,@SearchTerm nvarchar(200) AS BEGIN SET NOCOUNT ON; SELECT d.*,m.Name AS MedicineName,m.Strength FROM dbo.PrescriptionDetails d JOIN dbo.Medicines m ON m.MedicineId=d.MedicineId WHERE d.PrescriptionId=@PrescriptionId AND (m.Name LIKE N'%'+@SearchTerm+N'%' OR d.Dosage LIKE N'%'+@SearchTerm+N'%') ORDER BY d.PrescriptionDetailId; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_LabTests_Create @Name nvarchar(160),@Description nvarchar(500)=NULL,@DefaultCharge decimal(12,2)=0
AS BEGIN SET NOCOUNT ON; INSERT dbo.LabTests(Name,Description,DefaultCharge) VALUES(@Name,@Description,@DefaultCharge); SELECT CONVERT(int,SCOPE_IDENTITY()) AS LabTestId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_LabTests_Update @LabTestId int,@Name nvarchar(160),@Description nvarchar(500)=NULL,@DefaultCharge decimal(12,2)
AS BEGIN SET NOCOUNT ON; UPDATE dbo.LabTests SET Name=@Name,Description=@Description,DefaultCharge=@DefaultCharge WHERE LabTestId=@LabTestId; IF @@ROWCOUNT=0 THROW 51019,'Lab test not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_LabTests_Delete @LabTestId int
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.PatientLabReports WHERE LabTestId=@LabTestId) THROW 51020,'Lab test has report history and cannot be deleted.',1; DELETE dbo.LabTests WHERE LabTestId=@LabTestId; IF @@ROWCOUNT=0 THROW 51019,'Lab test not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_LabTests_GetAll AS BEGIN SET NOCOUNT ON; SELECT LabTestId,Name,Description,DefaultCharge FROM dbo.LabTests ORDER BY Name; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_LabTests_GetById @LabTestId int AS BEGIN SET NOCOUNT ON; SELECT LabTestId,Name,Description,DefaultCharge FROM dbo.LabTests WHERE LabTestId=@LabTestId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_LabTests_Search @SearchTerm nvarchar(160) AS BEGIN SET NOCOUNT ON; SELECT LabTestId,Name,Description,DefaultCharge FROM dbo.LabTests WHERE Name LIKE N'%'+@SearchTerm+N'%' ORDER BY Name; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PatientLabReports_Create @PatientId int,@LabTestId int,@DoctorId int=NULL
AS BEGIN SET NOCOUNT ON; INSERT dbo.PatientLabReports(PatientId,LabTestId,DoctorId) VALUES(@PatientId,@LabTestId,@DoctorId); SELECT CONVERT(int,SCOPE_IDENTITY()) AS PatientLabReportId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PatientLabReports_Update @PatientLabReportId int,@ResultSummary nvarchar(2000)=NULL,@DocumentPath nvarchar(500)=NULL,@Status nvarchar(20)
AS BEGIN SET NOCOUNT ON; UPDATE dbo.PatientLabReports SET ResultSummary=@ResultSummary,DocumentPath=@DocumentPath,Status=@Status WHERE PatientLabReportId=@PatientLabReportId; IF @@ROWCOUNT=0 THROW 51021,'Lab report not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PatientLabReports_Delete @PatientLabReportId int
AS BEGIN SET NOCOUNT ON; UPDATE dbo.PatientLabReports SET Status='Cancelled' WHERE PatientLabReportId=@PatientLabReportId; IF @@ROWCOUNT=0 THROW 51021,'Lab report not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PatientLabReports_GetAll @PatientId int=NULL,@Status nvarchar(20)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT r.PatientLabReportId,r.PatientId,l.Name AS TestName,r.DoctorId,r.OrderedAt,r.ResultSummary,r.DocumentPath,r.Status FROM dbo.PatientLabReports r JOIN dbo.LabTests l ON l.LabTestId=r.LabTestId WHERE (@PatientId IS NULL OR r.PatientId=@PatientId) AND (@Status IS NULL OR r.Status=@Status) ORDER BY r.OrderedAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PatientLabReports_GetById @PatientLabReportId int AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.PatientLabReports WHERE PatientLabReportId=@PatientLabReportId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PatientLabReports_Search @PatientId int,@SearchTerm nvarchar(160) AS BEGIN SET NOCOUNT ON; SELECT r.PatientLabReportId,r.PatientId,l.Name AS TestName,r.OrderedAt,r.Status,r.ResultSummary FROM dbo.PatientLabReports r JOIN dbo.LabTests l ON l.LabTestId=r.LabTestId WHERE r.PatientId=@PatientId AND (l.Name LIKE N'%'+@SearchTerm+N'%' OR r.Status LIKE N'%'+@SearchTerm+N'%') ORDER BY r.OrderedAt DESC; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Bills_Create @PatientId int,@BillNumber nvarchar(30),@DueAt date=NULL,@Items dbo.BillDetailInput READONLY
AS
BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; BEGIN TRY BEGIN TRANSACTION;
 INSERT dbo.Bills(PatientId,BillNumber,DueAt) VALUES(@PatientId,@BillNumber,@DueAt); DECLARE @BillId int=CONVERT(int,SCOPE_IDENTITY());
 INSERT dbo.BillDetails(BillId,Description,Quantity,UnitPrice) SELECT @BillId,Description,Quantity,UnitPrice FROM @Items;
 IF NOT EXISTS(SELECT 1 FROM dbo.BillDetails WHERE BillId=@BillId) THROW 51022,'Bill requires at least one detail line.',1;
 COMMIT; SELECT @BillId AS BillId;
 END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK; THROW; END CATCH END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Bills_UpdateStatus @BillId int,@Status nvarchar(20),@DueAt date=NULL
AS BEGIN SET NOCOUNT ON; UPDATE dbo.Bills SET Status=@Status,DueAt=@DueAt WHERE BillId=@BillId; IF @@ROWCOUNT=0 THROW 51023,'Bill not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Bills_Delete @BillId int
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.Payments WHERE BillId=@BillId) THROW 51024,'A bill with payments cannot be deleted.',1; DELETE dbo.BillDetails WHERE BillId=@BillId; DELETE dbo.Bills WHERE BillId=@BillId; IF @@ROWCOUNT=0 THROW 51023,'Bill not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Bills_GetAll @PatientId int=NULL,@Status nvarchar(20)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT b.BillId,b.PatientId,b.BillNumber,b.IssuedAt,b.DueAt,b.Status,ISNULL(x.Total,0) AS Total,ISNULL(p.Paid,0) AS Paid,ISNULL(x.Total,0)-ISNULL(p.Paid,0) AS Balance FROM dbo.Bills b OUTER APPLY(SELECT SUM(Quantity*UnitPrice) Total FROM dbo.BillDetails WHERE BillId=b.BillId)x OUTER APPLY(SELECT SUM(Amount) Paid FROM dbo.Payments WHERE BillId=b.BillId)p WHERE (@PatientId IS NULL OR b.PatientId=@PatientId) AND (@Status IS NULL OR b.Status=@Status) ORDER BY b.IssuedAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Bills_GetById @BillId int
AS BEGIN SET NOCOUNT ON; SELECT b.*,ISNULL(x.Total,0) AS Total,ISNULL(p.Paid,0) AS Paid FROM dbo.Bills b OUTER APPLY(SELECT SUM(Quantity*UnitPrice) Total FROM dbo.BillDetails WHERE BillId=b.BillId)x OUTER APPLY(SELECT SUM(Amount) Paid FROM dbo.Payments WHERE BillId=b.BillId)p WHERE b.BillId=@BillId; SELECT * FROM dbo.BillDetails WHERE BillId=@BillId; SELECT * FROM dbo.Payments WHERE BillId=@BillId ORDER BY PaidAt; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Bills_Search @SearchTerm nvarchar(100)
AS BEGIN SET NOCOUNT ON; SELECT TOP(100) b.BillId,b.PatientId,b.BillNumber,b.IssuedAt,b.Status,CONCAT(u.FirstName,' ',u.LastName) AS PatientName FROM dbo.Bills b JOIN dbo.Patients p ON p.PatientId=b.PatientId JOIN dbo.Users u ON u.UserId=p.UserId WHERE b.BillNumber LIKE N'%'+@SearchTerm+N'%' OR u.FirstName LIKE N'%'+@SearchTerm+N'%' OR u.LastName LIKE N'%'+@SearchTerm+N'%' ORDER BY b.IssuedAt DESC; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BillDetails_Create @BillId int,@Description nvarchar(250),@Quantity decimal(10,2),@UnitPrice decimal(12,2)
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.Payments WHERE BillId=@BillId) THROW 51031,'Cannot change bill lines after payment; issue an adjustment.',1; INSERT dbo.BillDetails(BillId,Description,Quantity,UnitPrice) VALUES(@BillId,@Description,@Quantity,@UnitPrice); SELECT CONVERT(int,SCOPE_IDENTITY()) AS BillDetailId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BillDetails_Update @BillDetailId int,@Description nvarchar(250),@Quantity decimal(10,2),@UnitPrice decimal(12,2)
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.Payments WHERE BillId=(SELECT BillId FROM dbo.BillDetails WHERE BillDetailId=@BillDetailId)) THROW 51031,'Cannot change bill lines after payment; issue an adjustment.',1; UPDATE dbo.BillDetails SET Description=@Description,Quantity=@Quantity,UnitPrice=@UnitPrice WHERE BillDetailId=@BillDetailId; IF @@ROWCOUNT=0 THROW 51032,'Bill detail not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BillDetails_Delete @BillDetailId int
AS BEGIN SET NOCOUNT ON; IF EXISTS(SELECT 1 FROM dbo.Payments WHERE BillId=(SELECT BillId FROM dbo.BillDetails WHERE BillDetailId=@BillDetailId)) THROW 51031,'Cannot change bill lines after payment; issue an adjustment.',1; DELETE dbo.BillDetails WHERE BillDetailId=@BillDetailId; IF @@ROWCOUNT=0 THROW 51032,'Bill detail not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BillDetails_GetAll @BillId int=NULL AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.BillDetails WHERE @BillId IS NULL OR BillId=@BillId ORDER BY BillId,BillDetailId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BillDetails_GetById @BillDetailId int AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.BillDetails WHERE BillDetailId=@BillDetailId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BillDetails_Search @BillId int,@SearchTerm nvarchar(250) AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.BillDetails WHERE BillId=@BillId AND Description LIKE N'%'+@SearchTerm+N'%' ORDER BY BillDetailId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Payments_Create @BillId int,@Amount decimal(12,2),@Method nvarchar(30),@TransactionReference nvarchar(100)=NULL
AS
BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; BEGIN TRY BEGIN TRANSACTION;
 DECLARE @Total decimal(14,2),@Paid decimal(14,2); SELECT @Total=SUM(Quantity*UnitPrice) FROM dbo.BillDetails WITH(UPDLOCK,HOLDLOCK) WHERE BillId=@BillId;
 IF @Total IS NULL THROW 51023,'Bill not found or has no line items.',1;
 SELECT @Paid=ISNULL(SUM(Amount),0) FROM dbo.Payments WITH(UPDLOCK,HOLDLOCK) WHERE BillId=@BillId;
 IF @Amount<=0 OR @Amount>@Total-@Paid THROW 51025,'Payment amount exceeds the outstanding bill balance.',1;
 INSERT dbo.Payments(BillId,Amount,Method,TransactionReference) VALUES(@BillId,@Amount,@Method,@TransactionReference);
 SET @Paid=@Paid+@Amount; UPDATE dbo.Bills SET Status=CASE WHEN @Paid=@Total THEN 'Paid' ELSE 'PartiallyPaid' END WHERE BillId=@BillId;
 COMMIT; SELECT CONVERT(int,SCOPE_IDENTITY()) AS PaymentId;
 END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK; THROW; END CATCH END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Payments_Delete @PaymentId int AS BEGIN SET NOCOUNT ON; THROW 51026,'Payments are immutable; issue a refund or adjustment transaction.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Payments_GetAll @BillId int=NULL,@From datetime2(0)=NULL,@To datetime2(0)=NULL,@PageNumber int=1,@PageSize int=50
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 200 THROW 51004,'Invalid paging values.',1; SELECT p.* FROM dbo.Payments p WHERE (@BillId IS NULL OR p.BillId=@BillId) AND (@From IS NULL OR p.PaidAt>=@From) AND (@To IS NULL OR p.PaidAt<@To) ORDER BY p.PaidAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Payments_GetById @PaymentId int AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.Payments WHERE PaymentId=@PaymentId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Payments_Search @SearchTerm nvarchar(100) AS BEGIN SET NOCOUNT ON; SELECT TOP(100) p.* FROM dbo.Payments p WHERE p.TransactionReference LIKE N'%'+@SearchTerm+N'%' OR p.Method LIKE N'%'+@SearchTerm+N'%' ORDER BY p.PaidAt DESC; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UserRoles_Assign @UserId int,@RoleId int AS BEGIN SET NOCOUNT ON; IF NOT EXISTS(SELECT 1 FROM dbo.UserRoles WHERE UserId=@UserId AND RoleId=@RoleId) INSERT dbo.UserRoles(UserId,RoleId) VALUES(@UserId,@RoleId); END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_UserRoles_Remove @UserId int,@RoleId int AS BEGIN SET NOCOUNT ON; DELETE dbo.UserRoles WHERE UserId=@UserId AND RoleId=@RoleId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_UserRoles_GetAll @UserId int=NULL AS BEGIN SET NOCOUNT ON; SELECT ur.UserId,u.Email,ur.RoleId,r.Name AS RoleName,ur.AssignedAt FROM dbo.UserRoles ur JOIN dbo.Users u ON u.UserId=ur.UserId JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE @UserId IS NULL OR ur.UserId=@UserId ORDER BY u.Email,r.Name; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_UserRoles_GetById @UserId int,@RoleId int AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.UserRoles WHERE UserId=@UserId AND RoleId=@RoleId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_UserRoles_Search @SearchTerm nvarchar(256) AS BEGIN SET NOCOUNT ON; SELECT ur.UserId,u.Email,ur.RoleId,r.Name AS RoleName FROM dbo.UserRoles ur JOIN dbo.Users u ON u.UserId=ur.UserId JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE u.Email LIKE N'%'+@SearchTerm+N'%' OR r.Name LIKE N'%'+@SearchTerm+N'%'; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permissions_Create @RoleId int,@PermissionKey nvarchar(100),@Description nvarchar(250)=NULL AS BEGIN SET NOCOUNT ON; INSERT dbo.Permissions(RoleId,PermissionKey,Description) VALUES(@RoleId,@PermissionKey,@Description); SELECT CONVERT(int,SCOPE_IDENTITY()) AS PermissionId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permissions_Update @PermissionId int,@PermissionKey nvarchar(100),@Description nvarchar(250)=NULL AS BEGIN SET NOCOUNT ON; UPDATE dbo.Permissions SET PermissionKey=@PermissionKey,Description=@Description WHERE PermissionId=@PermissionId; IF @@ROWCOUNT=0 THROW 51027,'Permission not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permissions_Delete @PermissionId int AS BEGIN SET NOCOUNT ON; DELETE dbo.Permissions WHERE PermissionId=@PermissionId; IF @@ROWCOUNT=0 THROW 51027,'Permission not found.',1; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permissions_GetAll @RoleId int=NULL AS BEGIN SET NOCOUNT ON; SELECT p.PermissionId,p.RoleId,r.Name AS RoleName,p.PermissionKey,p.Description FROM dbo.Permissions p JOIN dbo.Roles r ON r.RoleId=p.RoleId WHERE @RoleId IS NULL OR p.RoleId=@RoleId ORDER BY r.Name,p.PermissionKey; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permissions_GetById @PermissionId int AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.Permissions WHERE PermissionId=@PermissionId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permissions_Search @SearchTerm nvarchar(100) AS BEGIN SET NOCOUNT ON; SELECT PermissionId,RoleId,PermissionKey,Description FROM dbo.Permissions WHERE PermissionKey LIKE N'%'+@SearchTerm+N'%' OR Description LIKE N'%'+@SearchTerm+N'%'; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_AuditLogs_GetAll @From datetime2(0)=NULL,@To datetime2(0)=NULL,@PageNumber int=1,@PageSize int=100
AS BEGIN SET NOCOUNT ON; IF @PageNumber<1 OR @PageSize NOT BETWEEN 1 AND 500 THROW 51004,'Invalid paging values.',1; SELECT a.*,u.Email FROM dbo.AuditLogs a LEFT JOIN dbo.Users u ON u.UserId=a.UserId WHERE (@From IS NULL OR a.CreatedAt>=@From) AND (@To IS NULL OR a.CreatedAt<@To) ORDER BY a.CreatedAt DESC OFFSET (@PageNumber-1)*@PageSize ROWS FETCH NEXT @PageSize ROWS ONLY; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_AuditLogs_GetById @AuditLogId bigint AS BEGIN SET NOCOUNT ON; SELECT * FROM dbo.AuditLogs WHERE AuditLogId=@AuditLogId; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_AuditLogs_Search @SearchTerm nvarchar(200) AS BEGIN SET NOCOUNT ON; SELECT TOP(200) * FROM dbo.AuditLogs WHERE Action LIKE N'%'+@SearchTerm+N'%' OR EntityName LIKE N'%'+@SearchTerm+N'%' OR Details LIKE N'%'+@SearchTerm+N'%' ORDER BY CreatedAt DESC; END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Reports_AppointmentSummary @From date,@To date
AS BEGIN SET NOCOUNT ON; SELECT CONVERT(date,StartsAt) AS AppointmentDate,Status,COUNT_BIG(*) AS AppointmentCount FROM dbo.Appointments WHERE StartsAt>=@From AND StartsAt<DATEADD(day,1,@To) GROUP BY CONVERT(date,StartsAt),Status ORDER BY AppointmentDate,Status; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reports_MonthlyRevenue @Year int,@Month int
AS BEGIN SET NOCOUNT ON; SELECT COALESCE(SUM(Amount),0) AS Revenue,COUNT_BIG(*) AS PaymentCount FROM dbo.Payments WHERE PaidAt>=DATEFROMPARTS(@Year,@Month,1) AND PaidAt<DATEADD(month,1,DATEFROMPARTS(@Year,@Month,1)); END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reports_DoctorPerformance @From date,@To date
AS BEGIN SET NOCOUNT ON; SELECT d.DoctorId,CONCAT(u.FirstName,' ',u.LastName) AS DoctorName,d.Specialization,COUNT(a.AppointmentId) AS TotalAppointments,SUM(CASE WHEN a.Status='Completed' THEN 1 ELSE 0 END) AS CompletedAppointments FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Appointments a ON a.DoctorId=d.DoctorId AND a.StartsAt>=@From AND a.StartsAt<DATEADD(day,1,@To) GROUP BY d.DoctorId,u.FirstName,u.LastName,d.Specialization ORDER BY CompletedAppointments DESC; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reports_PendingBills
AS BEGIN SET NOCOUNT ON; SELECT b.BillId,b.BillNumber,b.PatientId,CONCAT(u.FirstName,' ',u.LastName) AS PatientName,b.IssuedAt,b.DueAt,ISNULL(t.Total,0) AS Total,ISNULL(p.Paid,0) AS Paid,ISNULL(t.Total,0)-ISNULL(p.Paid,0) AS Balance FROM dbo.Bills b JOIN dbo.Patients pt ON pt.PatientId=b.PatientId JOIN dbo.Users u ON u.UserId=pt.UserId OUTER APPLY(SELECT SUM(Quantity*UnitPrice) Total FROM dbo.BillDetails WHERE BillId=b.BillId)t OUTER APPLY(SELECT SUM(Amount) Paid FROM dbo.Payments WHERE BillId=b.BillId)p WHERE b.Status IN ('Pending','PartiallyPaid') ORDER BY b.DueAt; END;
GO

/* ===== END Database\003_EntityCrudProcedures.sql ===== */
GO
