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
