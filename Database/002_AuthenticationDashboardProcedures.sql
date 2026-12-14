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
