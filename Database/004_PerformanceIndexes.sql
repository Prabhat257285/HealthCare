/* Add narrow indexes used by dashboard and patient-portal read queries. Safe to rerun. */
USE HealthcareDB;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Patients') AND name=N'IX_Patients_Status_UserId')
    CREATE INDEX IX_Patients_Status_UserId ON dbo.Patients(Status,UserId);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Doctors') AND name=N'IX_Doctors_IsActive_UserId')
    CREATE INDEX IX_Doctors_IsActive_UserId ON dbo.Doctors(IsActive,UserId);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Bills') AND name=N'IX_Bills_Status_PatientId')
    CREATE INDEX IX_Bills_Status_PatientId ON dbo.Bills(Status,PatientId) INCLUDE(DueAt,IssuedAt);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Payments') AND name=N'IX_Payments_PaidAt_Amount')
    CREATE INDEX IX_Payments_PaidAt_Amount ON dbo.Payments(PaidAt) INCLUDE(Amount);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Payments') AND name=N'IX_Payments_BillId_Amount')
    CREATE INDEX IX_Payments_BillId_Amount ON dbo.Payments(BillId) INCLUDE(Amount);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.BillDetails') AND name=N'IX_BillDetails_BillId_Amounts')
    CREATE INDEX IX_BillDetails_BillId_Amounts ON dbo.BillDetails(BillId) INCLUDE(Quantity,UnitPrice);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Appointments') AND name=N'IX_Appointments_Patient_StartsAt')
    CREATE INDEX IX_Appointments_Patient_StartsAt ON dbo.Appointments(PatientId,StartsAt DESC) INCLUDE(DoctorId,EndsAt,Status);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.MedicalRecords') AND name=N'IX_MedicalRecords_Patient_RecordedAt')
    CREATE INDEX IX_MedicalRecords_Patient_RecordedAt ON dbo.MedicalRecords(PatientId,RecordedAt DESC) INCLUDE(DoctorId);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.PatientLabReports') AND name=N'IX_PatientLabReports_Patient_OrderedAt')
    CREATE INDEX IX_PatientLabReports_Patient_OrderedAt ON dbo.PatientLabReports(PatientId,OrderedAt DESC) INCLUDE(LabTestId,Status);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Prescriptions') AND name=N'IX_Prescriptions_Record_CreatedAt')
    CREATE INDEX IX_Prescriptions_Record_CreatedAt ON dbo.Prescriptions(MedicalRecordId,CreatedAt DESC);
GO
