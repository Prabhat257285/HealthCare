using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using HealthCare.Models;

namespace HealthCare.DAL
{
    public class DashboardRepository
    {
        private readonly string _connectionString = ConfigurationManager.ConnectionStrings["HealthcareDB"].ConnectionString;
        public AdminDashboardViewModel GetAdminDashboard()
        {
            var model = new AdminDashboardViewModel { Statistics = new DashboardStatistics(), TodaysAppointments = new List<DashboardAppointment>() };
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand("dbo.usp_Dashboard_GetAdminStatistics", connection))
            {
                command.CommandType = CommandType.StoredProcedure; connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (reader.Read()) model.Statistics = new DashboardStatistics { TotalPatients = reader.GetInt32(reader.GetOrdinal("TotalPatients")), TotalDoctors = reader.GetInt32(reader.GetOrdinal("TotalDoctors")), TotalAppointments = reader.GetInt32(reader.GetOrdinal("TotalAppointments")), TodaysAppointments = reader.GetInt32(reader.GetOrdinal("TodaysAppointments")), MonthlyRevenue = reader.GetDecimal(reader.GetOrdinal("MonthlyRevenue")), PendingBills = reader.GetInt32(reader.GetOrdinal("PendingBills")) };
                    if (reader.NextResult()) while (reader.Read()) model.TodaysAppointments.Add(new DashboardAppointment { AppointmentId = reader.GetInt32(reader.GetOrdinal("AppointmentId")), StartsAt = reader.GetDateTime(reader.GetOrdinal("StartsAt")), Status = reader.GetString(reader.GetOrdinal("Status")), PatientName = reader.GetString(reader.GetOrdinal("PatientName")), DoctorName = reader.GetString(reader.GetOrdinal("DoctorName")), Specialization = reader.GetString(reader.GetOrdinal("Specialization")) });
                }
            }
            return model;
        }
    }
}
