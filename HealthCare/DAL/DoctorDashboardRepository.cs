using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using HealthCare.Models;

namespace HealthCare.DAL
{
    public class DoctorDashboardRepository
    {
        private readonly string _connectionString = ConfigurationManager.ConnectionStrings["HealthcareDB"].ConnectionString;

        public DoctorDashboardViewModel GetForDoctor(string email)
        {
            var model = new DoctorDashboardViewModel { Appointments = new List<DoctorDashboardAppointment>() };
            int doctorId;
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"SELECT TOP(1) d.DoctorId, u.FirstName, u.LastName, d.Specialization, dp.Name AS DepartmentName
                FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Departments dp ON dp.DepartmentId=d.DepartmentId
                WHERE u.Email=@Email AND u.IsActive=1 AND d.IsActive=1", connection))
            {
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (!reader.Read()) return null;
                    doctorId = reader.GetInt32(0);
                    model.DisplayName = reader.GetString(1) + " " + reader.GetString(2);
                    model.Specialization = reader.GetString(3);
                    model.DepartmentName = reader.IsDBNull(4) ? "General" : reader.GetString(4);
                }
            }

            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"SELECT
                    SUM(CASE WHEN StartsAt >= CONVERT(date,GETDATE()) AND StartsAt < DATEADD(day,1,CONVERT(date,GETDATE())) AND Status NOT IN ('Cancelled','NoShow') THEN 1 ELSE 0 END) AS TodayCount,
                    SUM(CASE WHEN StartsAt >= GETDATE() AND Status IN ('Booked','Confirmed','CheckedIn') THEN 1 ELSE 0 END) AS UpcomingCount,
                    SUM(CASE WHEN Status='Completed' THEN 1 ELSE 0 END) AS CompletedCount
                FROM dbo.Appointments WHERE DoctorId=@DoctorId", connection))
            {
                command.Parameters.Add("@DoctorId", SqlDbType.Int).Value = doctorId;
                connection.Open();
                using (var reader = command.ExecuteReader())
                    if (reader.Read())
                    {
                        model.TodayAppointments = reader.IsDBNull(0) ? 0 : reader.GetInt32(0);
                        model.UpcomingAppointments = reader.IsDBNull(1) ? 0 : reader.GetInt32(1);
                        model.CompletedAppointments = reader.IsDBNull(2) ? 0 : reader.GetInt32(2);
                    }
            }

            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"SELECT TOP(100) a.AppointmentId,a.StartsAt,a.EndsAt,
                    CONCAT(pu.FirstName,' ',pu.LastName) AS PatientName,a.Status,a.Reason
                FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId
                WHERE a.DoctorId=@DoctorId AND a.StartsAt>=CONVERT(date,GETDATE()) AND a.Status NOT IN ('Cancelled','NoShow')
                ORDER BY a.StartsAt", connection))
            {
                command.Parameters.Add("@DoctorId", SqlDbType.Int).Value = doctorId;
                connection.Open();
                using (var reader = command.ExecuteReader())
                    while (reader.Read()) model.Appointments.Add(new DoctorDashboardAppointment
                    {
                        AppointmentId = reader.GetInt32(0), StartsAt = reader.GetDateTime(1), EndsAt = reader.GetDateTime(2),
                        PatientName = reader.GetString(3), Status = reader.GetString(4), Reason = reader.IsDBNull(5) ? "" : reader.GetString(5)
                    });
            }
            return model;
        }
    }
}
