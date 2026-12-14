using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using HealthCare.Models;

namespace HealthCare.DAL
{
    public class PatientPortalRepository
    {
        private readonly string _connectionString = ConfigurationManager.ConnectionStrings["HealthcareDB"].ConnectionString;

        public PatientDashboardViewModel GetDashboard(string email)
        {
            using (var connection = new SqlConnection(_connectionString))
            {
                connection.Open();
                var model = new PatientDashboardViewModel { Appointments = new List<PatientPortalAppointment>(), Doctors = GetDoctors(connection), RecentRecords = new List<PatientPortalRecord>() };
                using (var command = new SqlCommand("SELECT TOP(1) p.PatientId,u.FirstName,u.LastName FROM dbo.Patients p JOIN dbo.Users u ON u.UserId=p.UserId WHERE u.Email=@Email AND p.Status='Active'", connection))
                {
                    command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                    using (var reader = command.ExecuteReader())
                    {
                        if (!reader.Read()) return null;
                        model.DisplayName = reader.GetString(1) + " " + reader.GetString(2);
                    }
                }
                model.Appointments = ReadAppointments(connection, email, true);
                if (model.Appointments.Count > 0) model.NextAppointment = model.Appointments[0];
                using (var command = new SqlCommand(@"SELECT
 (SELECT COUNT(*) FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users u ON u.UserId=p.UserId WHERE u.Email=@Email AND a.StartsAt>=SYSUTCDATETIME() AND a.Status IN ('Booked','Confirmed','CheckedIn')),
 (SELECT COUNT(*) FROM dbo.MedicalRecords m JOIN dbo.Patients p ON p.PatientId=m.PatientId JOIN dbo.Users u ON u.UserId=p.UserId WHERE u.Email=@Email),
 (SELECT COUNT(*) FROM dbo.PatientLabReports r JOIN dbo.Patients p ON p.PatientId=r.PatientId JOIN dbo.Users u ON u.UserId=p.UserId WHERE u.Email=@Email AND r.Status IN ('Pending','InProgress')),
 (SELECT ISNULL(SUM(x.Balance),0) FROM (SELECT b.BillId,ISNULL(d.Total,0)-ISNULL(pay.Paid,0) AS Balance FROM dbo.Bills b JOIN dbo.Patients p ON p.PatientId=b.PatientId JOIN dbo.Users u ON u.UserId=p.UserId OUTER APPLY(SELECT SUM(Quantity*UnitPrice) Total FROM dbo.BillDetails WHERE BillId=b.BillId)d OUTER APPLY(SELECT SUM(Amount) Paid FROM dbo.Payments WHERE BillId=b.BillId)pay WHERE u.Email=@Email AND b.Status IN ('Pending','PartiallyPaid'))x)", connection))
                {
                    command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                    using (var reader = command.ExecuteReader()) if (reader.Read()) { model.UpcomingCount = reader.GetInt32(0); model.RecordCount = reader.GetInt32(1); model.PendingLabCount = reader.GetInt32(2); model.OutstandingBalance = reader.GetDecimal(3); }
                }
                model.RecentRecords = ReadRecords(connection, email, 4);
                return model;
            }
        }

        public IList<PatientPortalDoctor> GetDoctors()
        {
            using (var connection = new SqlConnection(_connectionString)) { connection.Open(); return GetDoctors(connection); }
        }

        public IList<PatientAppointmentSlot> GetDoctorAvailability(int doctorId, DateTime from, DateTime to)
        {
            var result = new List<PatientAppointmentSlot>();
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"SELECT StartsAt,EndsAt FROM dbo.Appointments WHERE DoctorId=@DoctorId AND Status IN ('Booked','Confirmed','CheckedIn') AND StartsAt>=@From AND StartsAt<@To ORDER BY StartsAt", connection))
            {
                command.Parameters.Add("@DoctorId", SqlDbType.Int).Value = doctorId;
                command.Parameters.Add("@From", SqlDbType.DateTime2).Value = from.ToUniversalTime();
                command.Parameters.Add("@To", SqlDbType.DateTime2).Value = to.ToUniversalTime();
                connection.Open();
                using (var reader = command.ExecuteReader()) while (reader.Read()) result.Add(new PatientAppointmentSlot { StartsAt = DateTime.SpecifyKind(reader.GetDateTime(0), DateTimeKind.Utc).ToLocalTime(), EndsAt = DateTime.SpecifyKind(reader.GetDateTime(1), DateTimeKind.Utc).ToLocalTime() });
            }
            return result;
        }

        private static IList<PatientPortalDoctor> GetDoctors(SqlConnection connection)
        {
            var result = new List<PatientPortalDoctor>();
            using (var command = new SqlCommand(@"SELECT d.DoctorId,CONCAT(u.FirstName,' ',u.LastName),d.Specialization,ISNULL(dp.Name,'General'),d.ConsultationFee
FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Departments dp ON dp.DepartmentId=d.DepartmentId
WHERE d.IsActive=1 AND u.IsActive=1 ORDER BY u.LastName,u.FirstName", connection))
            using (var reader = command.ExecuteReader()) while (reader.Read()) result.Add(new PatientPortalDoctor { DoctorId = reader.GetInt32(0), Name = reader.GetString(1), Specialization = reader.GetString(2), Department = reader.GetString(3), Fee = reader.GetDecimal(4) });
            return result;
        }

        public PatientSectionViewModel GetSection(string email, string section)
        {
            using (var connection = new SqlConnection(_connectionString))
            {
                connection.Open();
                var model = new PatientSectionViewModel { Appointments = new List<PatientPortalAppointment>(), Records = new List<PatientPortalRecord>(), Prescriptions = new List<PatientPortalPrescription>(), LabReports = new List<PatientPortalLabReport>(), Bills = new List<PatientPortalBill>() };
                if (section == "appointments") { model.Title = "My appointments"; model.Subtitle = "Review upcoming visits and your appointment history."; model.Appointments = ReadAppointments(connection, email, false); }
                else if (section == "records") { model.Title = "Medical records"; model.Subtitle = "Your visit summaries and care notes."; model.Records = ReadRecords(connection, email, 100); }
                else if (section == "prescriptions") { model.Title = "Prescriptions"; model.Subtitle = "Medication instructions recorded by your care team."; model.Prescriptions = ReadPrescriptions(connection, email); }
                else if (section == "labs") { model.Title = "Lab reports"; model.Subtitle = "Track ordered tests and review results shared by your care team."; model.LabReports = ReadLabs(connection, email); }
                else if (section == "bills") { model.Title = "Billing"; model.Subtitle = "Review invoices, payments, and outstanding balances."; model.Bills = ReadBills(connection, email); }
                return model;
            }
        }

        public void CreateAppointment(string email, int doctorId, DateTime startsAt, string reason)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"dbo.usp_Appointments_Create", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                connection.Open();
                command.Parameters.Add("@PatientId", SqlDbType.Int).Value = FindPatientId(connection, email);
                command.Parameters.Add("@DoctorId", SqlDbType.Int).Value = doctorId;
                command.Parameters.Add("@StartsAt", SqlDbType.DateTime2).Value = startsAt.ToUniversalTime();
                command.Parameters.Add("@EndsAt", SqlDbType.DateTime2).Value = startsAt.ToUniversalTime().AddMinutes(30);
                command.Parameters.Add("@Reason", SqlDbType.NVarChar, 500).Value = string.IsNullOrWhiteSpace(reason) ? (object)DBNull.Value : reason.Trim();
                command.ExecuteScalar();
            }
        }

        public bool CancelAppointment(string email, int appointmentId)
        {
            using (var connection = new SqlConnection(_connectionString))
            using (var command = new SqlCommand(@"UPDATE a SET Status='Cancelled' FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users u ON u.UserId=p.UserId WHERE a.AppointmentId=@AppointmentId AND u.Email=@Email AND a.StartsAt>SYSUTCDATETIME() AND a.Status IN ('Booked','Confirmed')", connection))
            {
                command.Parameters.Add("@AppointmentId", SqlDbType.Int).Value = appointmentId;
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                connection.Open(); return command.ExecuteNonQuery() == 1;
            }
        }

        private static int FindPatientId(SqlConnection connection, string email)
        {
            using (var command = new SqlCommand("SELECT p.PatientId FROM dbo.Patients p JOIN dbo.Users u ON u.UserId=p.UserId WHERE u.Email=@Email AND p.Status='Active'", connection))
            {
                command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email;
                if (connection.State != ConnectionState.Open) connection.Open();
                var value = command.ExecuteScalar();
                if (value == null) throw new InvalidOperationException("No active patient profile is linked to this account.");
                return Convert.ToInt32(value);
            }
        }

        private static List<PatientPortalAppointment> ReadAppointments(SqlConnection connection, string email, bool upcomingOnly)
        {
            var result = new List<PatientPortalAppointment>();
            var sql = @"SELECT TOP(100) a.AppointmentId,a.StartsAt,a.EndsAt,CONCAT(du.FirstName,' ',du.LastName),d.Specialization,a.Status,a.Reason
FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=a.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId
            WHERE pu.Email=@Email" + (upcomingOnly ? " AND a.StartsAt>=SYSUTCDATETIME() AND a.Status IN ('Booked','Confirmed','CheckedIn')" : "") + " ORDER BY a.StartsAt " + (upcomingOnly ? "ASC" : "DESC");
            using (var command = new SqlCommand(sql, connection)) { command.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = email; using (var reader = command.ExecuteReader()) while (reader.Read()) result.Add(new PatientPortalAppointment { AppointmentId=reader.GetInt32(0), StartsAt=reader.GetDateTime(1), EndsAt=reader.GetDateTime(2), DoctorName=reader.GetString(3), Specialization=reader.GetString(4), Status=reader.GetString(5), Reason=reader.IsDBNull(6)?"":reader.GetString(6) }); }
            return result;
        }

        private static List<PatientPortalRecord> ReadRecords(SqlConnection connection, string email, int count)
        {
            var result = new List<PatientPortalRecord>();
            using (var command = new SqlCommand(@"SELECT TOP(@Count) m.Diagnosis,m.Treatment,CONCAT(du.FirstName,' ',du.LastName),m.RecordedAt FROM dbo.MedicalRecords m JOIN dbo.Patients p ON p.PatientId=m.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=m.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId WHERE pu.Email=@Email ORDER BY m.RecordedAt DESC", connection))
            { command.Parameters.Add("@Count", SqlDbType.Int).Value = count; command.Parameters.Add("@Email", SqlDbType.NVarChar,256).Value=email; using(var reader=command.ExecuteReader()) while(reader.Read()) result.Add(new PatientPortalRecord { Diagnosis=reader.GetString(0), Treatment=reader.IsDBNull(1)?"":reader.GetString(1), DoctorName=reader.GetString(2), RecordedAt=reader.GetDateTime(3) }); }
            return result;
        }

        private static List<PatientPortalPrescription> ReadPrescriptions(SqlConnection connection, string email)
        {
            var result=new List<PatientPortalPrescription>();
            using(var command=new SqlCommand(@"SELECT pr.CreatedAt,med.Name,med.Strength,pd.Dosage,pd.Frequency,pd.DurationDays,pd.Instructions,pr.Instructions FROM dbo.Prescriptions pr JOIN dbo.MedicalRecords mr ON mr.MedicalRecordId=pr.MedicalRecordId JOIN dbo.Patients p ON p.PatientId=mr.PatientId JOIN dbo.Users u ON u.UserId=p.UserId LEFT JOIN dbo.PrescriptionDetails pd ON pd.PrescriptionId=pr.PrescriptionId LEFT JOIN dbo.Medicines med ON med.MedicineId=pd.MedicineId WHERE u.Email=@Email ORDER BY pr.CreatedAt DESC",connection))
            {command.Parameters.Add("@Email",SqlDbType.NVarChar,256).Value=email;using(var reader=command.ExecuteReader())while(reader.Read())result.Add(new PatientPortalPrescription {CreatedAt=reader.GetDateTime(0),Medicine=reader.IsDBNull(1)?"Prescription":reader.GetString(1),Strength=reader.IsDBNull(2)?"":reader.GetString(2),Dosage=reader.IsDBNull(3)?"":reader.GetString(3),Frequency=reader.IsDBNull(4)?"":reader.GetString(4),DurationDays=reader.IsDBNull(5)?(short)0:reader.GetInt16(5),Instructions=reader.IsDBNull(6)?(reader.IsDBNull(7)?"":reader.GetString(7)):reader.GetString(6)});}
            return result;
        }

        private static List<PatientPortalLabReport> ReadLabs(SqlConnection connection,string email)
        {
            var result=new List<PatientPortalLabReport>();using(var command=new SqlCommand(@"SELECT l.Name,r.OrderedAt,r.Status,r.ResultSummary FROM dbo.PatientLabReports r JOIN dbo.Patients p ON p.PatientId=r.PatientId JOIN dbo.Users u ON u.UserId=p.UserId JOIN dbo.LabTests l ON l.LabTestId=r.LabTestId WHERE u.Email=@Email ORDER BY r.OrderedAt DESC",connection)){command.Parameters.Add("@Email",SqlDbType.NVarChar,256).Value=email;using(var reader=command.ExecuteReader())while(reader.Read())result.Add(new PatientPortalLabReport{TestName=reader.GetString(0),OrderedAt=reader.GetDateTime(1),Status=reader.GetString(2),ResultSummary=reader.IsDBNull(3)?"":reader.GetString(3)});}return result;
        }

        private static List<PatientPortalBill> ReadBills(SqlConnection connection,string email)
        {
            var result=new List<PatientPortalBill>();using(var command=new SqlCommand(@"SELECT b.BillId,b.BillNumber,b.IssuedAt,b.DueAt,b.Status,ISNULL(x.Total,0),ISNULL(y.Paid,0),ISNULL(x.Total,0)-ISNULL(y.Paid,0) FROM dbo.Bills b JOIN dbo.Patients p ON p.PatientId=b.PatientId JOIN dbo.Users u ON u.UserId=p.UserId OUTER APPLY(SELECT SUM(Quantity*UnitPrice) Total FROM dbo.BillDetails WHERE BillId=b.BillId)x OUTER APPLY(SELECT SUM(Amount) Paid FROM dbo.Payments WHERE BillId=b.BillId)y WHERE u.Email=@Email ORDER BY b.IssuedAt DESC",connection)){command.Parameters.Add("@Email",SqlDbType.NVarChar,256).Value=email;using(var reader=command.ExecuteReader())while(reader.Read())result.Add(new PatientPortalBill{BillId=reader.GetInt32(0),BillNumber=reader.GetString(1),IssuedAt=reader.GetDateTime(2),DueAt=reader.IsDBNull(3)?(DateTime?)null:reader.GetDateTime(3),Status=reader.GetString(4),Total=reader.GetDecimal(5),Paid=reader.GetDecimal(6),Balance=reader.GetDecimal(7)});}return result;
        }
    }
}
