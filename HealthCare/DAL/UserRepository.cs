using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;

namespace HealthCare.DAL
{
    public class LoginUser
    {
        public int UserId; public string Email; public string PasswordHash; public string PasswordSalt;
        public string FirstName; public string LastName; public bool IsActive; public bool IsLocked; public int FailedLoginCount; public string RoleName;
    }

    public class UserRepository
    {
        private readonly string _connectionString = ConfigurationManager.ConnectionStrings["HealthcareDB"].ConnectionString;

        public LoginUser FindForLogin(string email)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("dbo.usp_Users_GetForLogin", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (!reader.Read()) return null;
                    return new LoginUser { UserId = reader.GetInt32(reader.GetOrdinal("UserId")), Email = reader.GetString(reader.GetOrdinal("Email")), PasswordHash = reader.GetString(reader.GetOrdinal("PasswordHash")), PasswordSalt = reader.GetString(reader.GetOrdinal("PasswordSalt")), FirstName = reader.GetString(reader.GetOrdinal("FirstName")), LastName = reader.GetString(reader.GetOrdinal("LastName")), IsActive = reader.GetBoolean(reader.GetOrdinal("IsActive")), IsLocked = reader.GetBoolean(reader.GetOrdinal("IsLocked")), FailedLoginCount = reader.GetInt32(reader.GetOrdinal("FailedLoginCount")), RoleName = reader.IsDBNull(reader.GetOrdinal("RoleName")) ? null : reader.GetString(reader.GetOrdinal("RoleName")) };
                }
            }
        }

        public LoginUser FindByEmail(string email)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"SELECT TOP 1 u.UserId,u.Email,u.PasswordHash,u.PasswordSalt,u.FirstName,u.LastName,u.IsActive,u.IsLocked,u.FailedLoginCount,r.Name AS RoleName FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId=u.UserId LEFT JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE u.Email=LOWER(LTRIM(RTRIM(@Email))) ORDER BY CASE r.Name WHEN 'Admin' THEN 0 WHEN 'Doctor' THEN 1 ELSE 2 END", connection))
            {
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (!reader.Read()) return null;
                    return new LoginUser { UserId=reader.GetInt32(0), Email=reader.GetString(1), PasswordHash=reader.GetString(2), PasswordSalt=reader.GetString(3), FirstName=reader.GetString(4), LastName=reader.GetString(5), IsActive=reader.GetBoolean(6), IsLocked=reader.GetBoolean(7), FailedLoginCount=reader.GetInt32(8), RoleName=reader.IsDBNull(9)?null:reader.GetString(9) };
                }
            }
        }

        public LoginUser FindOrCreateGooglePatient(string email, string firstName, string lastName)
        {
            LoginUser user;
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("dbo.usp_Users_FindOrCreateGooglePatient", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                command.Parameters.Add("@FirstName", SqlDbType.NVarChar, 100).Value = string.IsNullOrWhiteSpace(firstName) ? "Google" : firstName;
                command.Parameters.Add("@LastName", SqlDbType.NVarChar, 100).Value = string.IsNullOrWhiteSpace(lastName) ? "User" : lastName;
                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (!reader.Read()) return null;
                    user = new LoginUser { UserId=reader.GetInt32(0), Email=reader.GetString(1), PasswordHash=reader.GetString(2), PasswordSalt=reader.GetString(3), FirstName=reader.GetString(4), LastName=reader.GetString(5), IsActive=reader.GetBoolean(6), IsLocked=reader.GetBoolean(7), FailedLoginCount=reader.GetInt32(8), RoleName=reader.IsDBNull(9)?null:reader.GetString(9) };
                }
            }
            if (string.Equals(user.RoleName, "Patient", StringComparison.OrdinalIgnoreCase))
            {
                using (var connection = new SqlConnection(_connectionString))
                using (var command = new SqlCommand(@"IF NOT EXISTS(SELECT 1 FROM dbo.Patients WHERE UserId=@UserId)
 AND EXISTS(SELECT 1 FROM dbo.UserRoles ur JOIN dbo.Roles r ON r.RoleId=ur.RoleId WHERE ur.UserId=@UserId AND r.Name='Patient')
 INSERT dbo.Patients(UserId) VALUES(@UserId)", connection))
                {
                    command.Parameters.Add("@UserId", SqlDbType.Int).Value = user.UserId;
                    connection.Open(); command.ExecuteNonQuery();
                }
            }
            return user;
        }

        public int Create(string email, string hash, string salt, string first, string last, string role)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("dbo.usp_Users_Create", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                command.Parameters.Add("@PasswordHash", SqlDbType.NVarChar, 512).Value = hash;
                command.Parameters.Add("@PasswordSalt", SqlDbType.NVarChar, 256).Value = salt;
                command.Parameters.Add("@FirstName", SqlDbType.NVarChar, 100).Value = first;
                command.Parameters.Add("@LastName", SqlDbType.NVarChar, 100).Value = last;
                command.Parameters.Add("@Phone", SqlDbType.NVarChar, 30).Value = DBNull.Value;
                command.Parameters.Add("@RoleName", SqlDbType.NVarChar, 50).Value = role;
                connection.Open();
                return Convert.ToInt32(command.ExecuteScalar());
            }
        }

        public int CreatePatient(string email, string hash, string salt, string first, string last, string phone)
        {
            using (var connection = new SqlConnection(_connectionString))
            {
                connection.Open();
                using (var transaction = connection.BeginTransaction())
                using (var command = new SqlCommand(@"DECLARE @UserId int;
INSERT dbo.Users(Email,PasswordHash,PasswordSalt,FirstName,LastName,Phone)
VALUES(LOWER(LTRIM(RTRIM(@Email))),@PasswordHash,@PasswordSalt,@FirstName,@LastName,@Phone);
SET @UserId=CONVERT(int,SCOPE_IDENTITY());
INSERT dbo.UserRoles(UserId,RoleId) SELECT @UserId,RoleId FROM dbo.Roles WHERE Name='Patient';
IF @@ROWCOUNT=0 THROW 50001,'Patient role is not configured.',1;
INSERT dbo.Patients(UserId) VALUES(@UserId);
SELECT @UserId;", connection, transaction))
                {
                    command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                    command.Parameters.Add("@PasswordHash", SqlDbType.NVarChar, 512).Value = hash;
                    command.Parameters.Add("@PasswordSalt", SqlDbType.NVarChar, 256).Value = salt;
                    command.Parameters.Add("@FirstName", SqlDbType.NVarChar, 100).Value = first;
                    command.Parameters.Add("@LastName", SqlDbType.NVarChar, 100).Value = last;
                    command.Parameters.Add("@Phone", SqlDbType.NVarChar, 30).Value = string.IsNullOrWhiteSpace(phone) ? (object)DBNull.Value : phone;
                    try { var id = Convert.ToInt32(command.ExecuteScalar()); transaction.Commit(); return id; }
                    catch { transaction.Rollback(); throw; }
                }
            }
        }

        public int CreatePendingDoctor(string email, string hash, string salt, string first, string last, string phone, string licenseNumber, string specialization, string biography)
        {
            using (var connection = new SqlConnection(_connectionString))
            {
                connection.Open();
                using (var transaction = connection.BeginTransaction())
                using (var command = new SqlCommand(@"DECLARE @UserId int;
INSERT dbo.Users(Email,PasswordHash,PasswordSalt,FirstName,LastName,Phone)
VALUES(LOWER(LTRIM(RTRIM(@Email))),@PasswordHash,@PasswordSalt,@FirstName,@LastName,@Phone);
SET @UserId=CONVERT(int,SCOPE_IDENTITY());
INSERT dbo.UserRoles(UserId,RoleId) SELECT @UserId,RoleId FROM dbo.Roles WHERE Name='Doctor';
IF @@ROWCOUNT=0 THROW 50001,'Doctor role is not configured.',1;
INSERT dbo.Doctors(UserId,LicenseNumber,Specialization,Biography,IsActive) VALUES(@UserId,@LicenseNumber,@Specialization,@Biography,0);
SELECT @UserId;", connection, transaction))
                {
                    command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                    command.Parameters.Add("@PasswordHash", SqlDbType.NVarChar, 512).Value = hash;
                    command.Parameters.Add("@PasswordSalt", SqlDbType.NVarChar, 256).Value = salt;
                    command.Parameters.Add("@FirstName", SqlDbType.NVarChar, 100).Value = first;
                    command.Parameters.Add("@LastName", SqlDbType.NVarChar, 100).Value = last;
                    command.Parameters.Add("@Phone", SqlDbType.NVarChar, 30).Value = string.IsNullOrWhiteSpace(phone) ? (object)DBNull.Value : phone;
                    command.Parameters.Add("@LicenseNumber", SqlDbType.NVarChar, 80).Value = licenseNumber;
                    command.Parameters.Add("@Specialization", SqlDbType.NVarChar, 120).Value = specialization;
                    command.Parameters.Add("@Biography", SqlDbType.NVarChar, 1000).Value = string.IsNullOrWhiteSpace(biography) ? (object)DBNull.Value : biography;
                    try { var id = Convert.ToInt32(command.ExecuteScalar()); transaction.Commit(); return id; }
                    catch { transaction.Rollback(); throw; }
                }
            }
        }

        public bool IsActiveDoctor(int userId)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("SELECT CASE WHEN EXISTS(SELECT 1 FROM dbo.Doctors WHERE UserId=@UserId AND IsActive=1) THEN 1 ELSE 0 END", connection))
            {
                command.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                connection.Open(); return Convert.ToBoolean(command.ExecuteScalar());
            }
        }

        public void RecordLogin(int userId, bool succeeded)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("dbo.usp_Users_RecordLogin", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                command.Parameters.Add("@Succeeded", SqlDbType.Bit).Value = succeeded;
                connection.Open(); command.ExecuteNonQuery();
            }
        }

        public bool AnyUsers()
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("SELECT CASE WHEN EXISTS(SELECT 1 FROM dbo.Users) THEN 1 ELSE 0 END", connection))
            { connection.Open(); return Convert.ToBoolean(command.ExecuteScalar()); }
        }

        public LoginUser FindById(int userId)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"SELECT u.UserId, u.Email, u.PasswordHash, u.PasswordSalt, u.FirstName, u.LastName, u.IsActive, r.Name FROM dbo.Users u LEFT JOIN dbo.UserRoles ur ON ur.UserId = u.UserId LEFT JOIN dbo.Roles r ON r.RoleId = ur.RoleId WHERE u.UserId = @UserId", connection))
            {
                command.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (!reader.Read()) return null;
                    return new LoginUser { UserId = reader.GetInt32(0), Email = reader.GetString(1), PasswordHash = reader.GetString(2), PasswordSalt = reader.GetString(3), FirstName = reader.GetString(4), LastName = reader.GetString(5), IsActive = reader.GetBoolean(6), RoleName = reader.IsDBNull(7) ? null : reader.GetString(7) };
                }
            }
        }

        public bool UpdateProfile(int userId, string email, string firstName, string lastName)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("UPDATE dbo.Users SET Email = @Email, FirstName = @FirstName, LastName = @LastName WHERE UserId = @UserId", connection))
            {
                command.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                command.Parameters.Add("@FirstName", SqlDbType.NVarChar, 100).Value = firstName;
                command.Parameters.Add("@LastName", SqlDbType.NVarChar, 100).Value = lastName;
                connection.Open(); return command.ExecuteNonQuery() == 1;
            }
        }

        public void UpdatePassword(int userId, string hash, string salt)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("UPDATE dbo.Users SET PasswordHash = @PasswordHash, PasswordSalt = @PasswordSalt WHERE UserId = @UserId", connection))
            {
                command.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                command.Parameters.Add("@PasswordHash", SqlDbType.NVarChar, 512).Value = hash;
                command.Parameters.Add("@PasswordSalt", SqlDbType.NVarChar, 256).Value = salt;
                connection.Open(); command.ExecuteNonQuery();
            }
        }
    }
}
