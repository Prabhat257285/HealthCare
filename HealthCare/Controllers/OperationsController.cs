using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Web.Mvc;

namespace HealthCare.Controllers
{
    [Authorize(Roles = "Admin")]
    public class OperationsController : Controller
    {
        private readonly string _cs = ConfigurationManager.ConnectionStrings["HealthcareDB"].ConnectionString;

        public ActionResult Patients() { return Page("Patients", "Patient", @"SELECT TOP 200 p.PatientId AS ID, CONCAT(u.FirstName,' ',u.LastName) AS Name,u.Email,u.Phone,p.DateOfBirth,p.Gender,p.BloodGroup,p.Status FROM dbo.Patients p JOIN dbo.Users u ON u.UserId=p.UserId ORDER BY p.PatientId DESC", "Name,Email,Phone,Password,DateOfBirth,Gender,BloodGroup,Address,EmergencyContact"); }
        public ActionResult Doctors() { return Page("Doctors", "Doctor", @"SELECT TOP 200 d.DoctorId AS ID,CONCAT(u.FirstName,' ',u.LastName) AS Name,u.Email,d.Specialization,dp.Name AS Department,d.LicenseNumber,d.ConsultationFee,d.IsActive FROM dbo.Doctors d JOIN dbo.Users u ON u.UserId=d.UserId LEFT JOIN dbo.Departments dp ON dp.DepartmentId=d.DepartmentId ORDER BY d.DoctorId DESC", "Name,Email,Phone,Password,LicenseNumber,Specialization,ConsultationFee,Biography"); }
        public ActionResult Appointments() { return Page("Appointments", "Appointment", @"SELECT TOP 200 a.AppointmentId AS ID,CONCAT(pu.FirstName,' ',pu.LastName) AS Patient,CONCAT(du.FirstName,' ',du.LastName) AS Doctor,a.StartsAt,a.EndsAt,a.Status,a.Reason FROM dbo.Appointments a JOIN dbo.Patients p ON p.PatientId=a.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=a.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId ORDER BY a.StartsAt DESC", "PatientId,DoctorId,StartsAt,EndsAt,Reason"); }
        public ActionResult MedicalRecords() { return Page("Medical records", "MedicalRecord", @"SELECT TOP 200 m.MedicalRecordId AS ID,CONCAT(pu.FirstName,' ',pu.LastName) AS Patient,CONCAT(du.FirstName,' ',du.LastName) AS Doctor,m.Diagnosis,m.Treatment,m.RecordedAt FROM dbo.MedicalRecords m JOIN dbo.Patients p ON p.PatientId=m.PatientId JOIN dbo.Users pu ON pu.UserId=p.UserId JOIN dbo.Doctors d ON d.DoctorId=m.DoctorId JOIN dbo.Users du ON du.UserId=d.UserId ORDER BY m.RecordedAt DESC", "PatientId,DoctorId,Diagnosis,Treatment,Notes"); }
        public ActionResult Billing() { return Page("Billing", "Bill", @"SELECT TOP 200 b.BillId AS ID,b.BillNumber,CONCAT(u.FirstName,' ',u.LastName) AS Patient,b.IssuedAt,b.DueAt,b.Status,ISNULL(x.Total,0) AS Total,ISNULL(p.Paid,0) AS Paid,ISNULL(x.Total,0)-ISNULL(p.Paid,0) AS Balance FROM dbo.Bills b JOIN dbo.Patients pt ON pt.PatientId=b.PatientId JOIN dbo.Users u ON u.UserId=pt.UserId OUTER APPLY(SELECT SUM(Quantity*UnitPrice) Total FROM dbo.BillDetails WHERE BillId=b.BillId)x OUTER APPLY(SELECT SUM(Amount) Paid FROM dbo.Payments WHERE BillId=b.BillId)p ORDER BY b.IssuedAt DESC", "PatientId,DueAt,Description,Quantity,UnitPrice"); }
        public ActionResult Schedules() { return Page("Doctor schedules", "Schedule", @"SELECT s.ScheduleId AS ID,CONCAT(u.FirstName,' ',u.LastName) AS Doctor,CHOOSE(s.DayOfWeek,'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday') AS Day,s.StartTime,s.EndTime,s.SlotMinutes,s.IsActive FROM dbo.DoctorSchedules s JOIN dbo.Doctors d ON d.DoctorId=s.DoctorId JOIN dbo.Users u ON u.UserId=d.UserId ORDER BY s.DoctorId,s.DayOfWeek", "DoctorId,DayOfWeek,StartTime,EndTime,SlotMinutes"); }

        public ActionResult Reports()
        {
            ViewBag.Title = "Reports"; ViewBag.Kind = "Report"; ViewBag.Fields = "From,To";
            using (var c = new SqlConnection(_cs)) using (var cmd = new SqlCommand(@"SELECT 'Patients' AS Metric,COUNT(*) AS Value FROM dbo.Patients WHERE Status='Active' UNION ALL SELECT 'Doctors',COUNT(*) FROM dbo.Doctors WHERE IsActive=1 UNION ALL SELECT 'Appointments this month',COUNT(*) FROM dbo.Appointments WHERE StartsAt>=DATEFROMPARTS(YEAR(GETDATE()),MONTH(GETDATE()),1) AND Status<>'Cancelled' UNION ALL SELECT 'Revenue this month',CONVERT(int,ISNULL(SUM(Amount),0)) FROM dbo.Payments WHERE PaidAt>=DATEFROMPARTS(YEAR(GETDATE()),MONTH(GETDATE()),1) UNION ALL SELECT 'Outstanding bills',COUNT(*) FROM dbo.Bills WHERE Status IN ('Pending','PartiallyPaid')", c)) { c.Open(); ViewBag.Rows = ReadTable(cmd); }
            return View("Page");
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult RecordPayment(int billId, decimal amount, string method, string transactionReference)
        {
            try { using (var c = new SqlConnection(_cs)) using (var cmd = new SqlCommand("dbo.usp_Payments_Create", c)) { cmd.CommandType = CommandType.StoredProcedure; cmd.Parameters.AddWithValue("@BillId", billId); cmd.Parameters.AddWithValue("@Amount", amount); cmd.Parameters.AddWithValue("@Method", method); cmd.Parameters.AddWithValue("@TransactionReference", (object)transactionReference ?? DBNull.Value); c.Open(); cmd.ExecuteNonQuery(); } TempData["Message"] = "Payment recorded."; }
            catch { TempData["Error"] = "Payment could not be recorded. Verify the bill balance, amount, and payment method."; }
            return RedirectToAction("Billing");
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult Create(string kind, FormCollection f)
        {
            if (kind != "Patient" && kind != "Doctor" && kind != "Appointment" && kind != "MedicalRecord" && kind != "Bill" && kind != "Schedule") { TempData["Error"] = "Unsupported record type."; return RedirectToAction("Index", "Admin"); }
            try
            {
                using (var c = new SqlConnection(_cs)) { c.Open(); CreateEntry(c, kind, f); }
                TempData["Message"] = kind + " saved successfully.";
            }
            catch (Exception ex) { TempData["Error"] = ex is SqlException ? "Could not save. Check required fields, duplicate email/license, and linked record IDs." : ex.Message; }
            return RedirectToAction(RouteFor(kind));
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult UpdateStatus(string kind, int id, string status)
        {
            if (kind != "Patient" && kind != "Doctor" && kind != "Appointment" && kind != "Bill") return RedirectToAction("Index", "Admin");
            var allowed = kind == "Patient" ? new[] { "Active", "Inactive", "Deceased" } : kind == "Doctor" ? new[] { "Active", "Inactive" } : kind == "Appointment" ? new[] { "Booked", "Confirmed", "CheckedIn", "Completed", "Cancelled", "NoShow" } : new[] { "Pending", "PartiallyPaid", "Paid", "Void" };
            if (Array.IndexOf(allowed, status) < 0 || kind == "Bill" && status == "Paid") { TempData["Error"] = "That status change is not allowed."; return RedirectToAction(RouteFor(kind)); }
            var sql = kind == "Patient" ? "UPDATE dbo.Patients SET Status=@s WHERE PatientId=@id" : kind == "Doctor" ? "UPDATE dbo.Doctors SET IsActive=CASE WHEN @s='Active' THEN 1 ELSE 0 END WHERE DoctorId=@id" : kind == "Appointment" ? "UPDATE dbo.Appointments SET Status=@s WHERE AppointmentId=@id" : "UPDATE dbo.Bills SET Status=@s WHERE BillId=@id";
            try { using (var c = new SqlConnection(_cs)) using (var cmd = new SqlCommand(sql, c)) { cmd.Parameters.AddWithValue("@s", status); cmd.Parameters.AddWithValue("@id", id); c.Open(); cmd.ExecuteNonQuery(); } TempData["Message"] = "Status updated."; }
            catch { TempData["Error"] = "Unable to update status."; }
            return RedirectToAction(RouteFor(kind));
        }

        private ActionResult Page(string title, string kind, string query, string fields)
        {
            ViewBag.Title = title; ViewBag.Kind = kind; ViewBag.Fields = fields;
            using (var c = new SqlConnection(_cs)) using (var cmd = new SqlCommand(query, c)) { c.Open(); ViewBag.Rows = ReadTable(cmd); }
            return View("Page");
        }
        private static DataTable ReadTable(SqlCommand cmd) { var t = new DataTable(); using (var a = new SqlDataAdapter(cmd)) a.Fill(t); return t; }
        private static string RouteFor(string kind) { switch (kind) { case "Patient": return "Patients"; case "Doctor": return "Doctors"; case "Appointment": return "Appointments"; case "MedicalRecord": return "MedicalRecords"; case "Bill": return "Billing"; default: return "Schedules"; } }

        private static void CreateEntry(SqlConnection c, string kind, FormCollection f)
        {
            if (kind == "Patient" || kind == "Doctor")
            {
                using (var tx = c.BeginTransaction())
                {
                    int userId;
                    using (var cmd = new SqlCommand("INSERT dbo.Users(Email,PasswordHash,PasswordSalt,FirstName,LastName,Phone) VALUES(@e,@h,@s,@f,@l,@p); SELECT CONVERT(int,SCOPE_IDENTITY());", c, tx))
                    {
                        string hash, salt; HealthCare.Common.PasswordHasher.CreateHash(string.IsNullOrWhiteSpace(f["Password"]) ? Guid.NewGuid().ToString("N") : f["Password"], out hash, out salt);
                        cmd.Parameters.AddWithValue("@e", V(f,"Email").Trim().ToLowerInvariant()); cmd.Parameters.AddWithValue("@h",hash); cmd.Parameters.AddWithValue("@s",salt); cmd.Parameters.AddWithValue("@f",Part(V(f,"Name"),0)); cmd.Parameters.AddWithValue("@l",Part(V(f,"Name"),1)); cmd.Parameters.AddWithValue("@p",(object)f["Phone"] ?? DBNull.Value); userId=(int)cmd.ExecuteScalar();
                    }
                    var role=kind=="Patient"?"Patient":"Doctor";
                    using(var cmd=new SqlCommand("INSERT dbo.UserRoles(UserId,RoleId) SELECT @u,RoleId FROM dbo.Roles WHERE Name=@r",c,tx)){cmd.Parameters.AddWithValue("@u",userId);cmd.Parameters.AddWithValue("@r",role);cmd.ExecuteNonQuery();}
                    if(kind=="Patient") using(var cmd=new SqlCommand("INSERT dbo.Patients(UserId,DateOfBirth,Gender,BloodGroup,Address,EmergencyContact) VALUES(@u,@dob,@g,@b,@a,@ec)",c,tx)){cmd.Parameters.AddWithValue("@u",userId);cmd.Parameters.AddWithValue("@dob",DbDate(f["DateOfBirth"]));cmd.Parameters.AddWithValue("@g",Db(f["Gender"]));cmd.Parameters.AddWithValue("@b",Db(f["BloodGroup"]));cmd.Parameters.AddWithValue("@a",Db(f["Address"]));cmd.Parameters.AddWithValue("@ec",Db(f["EmergencyContact"]));cmd.ExecuteNonQuery();}
                    else using(var cmd=new SqlCommand("INSERT dbo.Doctors(UserId,LicenseNumber,Specialization,ConsultationFee,Biography) VALUES(@u,@lic,@sp,@fee,@bio)",c,tx)){cmd.Parameters.AddWithValue("@u",userId);cmd.Parameters.AddWithValue("@lic",V(f,"LicenseNumber"));cmd.Parameters.AddWithValue("@sp",V(f,"Specialization"));cmd.Parameters.AddWithValue("@fee",decimal.Parse(V(f,"ConsultationFee")));cmd.Parameters.AddWithValue("@bio",Db(f["Biography"]));cmd.ExecuteNonQuery();}
                    tx.Commit(); return;
                }
            }
            string sql;
            if(kind=="Appointment") sql="dbo.usp_Appointments_Create";
            else if(kind=="MedicalRecord") sql="INSERT dbo.MedicalRecords(PatientId,DoctorId,Diagnosis,Treatment,Notes) VALUES(@p,@d,@diag,@t,@n)";
            else if(kind=="Bill") sql="DECLARE @id int; INSERT dbo.Bills(PatientId,BillNumber,DueAt) VALUES(@p,@num,@due); SET @id=SCOPE_IDENTITY(); INSERT dbo.BillDetails(BillId,Description,Quantity,UnitPrice) VALUES(@id,@desc,@qty,@price)";
            else sql="INSERT dbo.DoctorSchedules(DoctorId,DayOfWeek,StartTime,EndTime,SlotMinutes) VALUES(@d,@day,@start,@end,@slot)";
            using(var cmd=new SqlCommand(sql,c))
            {
                if(kind=="Appointment") cmd.CommandType=CommandType.StoredProcedure;
                if(kind=="Appointment"){cmd.Parameters.AddWithValue("@p",int.Parse(V(f,"PatientId")));cmd.Parameters.AddWithValue("@d",int.Parse(V(f,"DoctorId")));cmd.Parameters.AddWithValue("@s",DateTime.Parse(V(f,"StartsAt")));cmd.Parameters.AddWithValue("@e",DateTime.Parse(V(f,"EndsAt")));cmd.Parameters.AddWithValue("@r",Db(f["Reason"]));}
                else if(kind=="MedicalRecord"){cmd.Parameters.AddWithValue("@p",int.Parse(V(f,"PatientId")));cmd.Parameters.AddWithValue("@d",int.Parse(V(f,"DoctorId")));cmd.Parameters.AddWithValue("@diag",V(f,"Diagnosis"));cmd.Parameters.AddWithValue("@t",Db(f["Treatment"]));cmd.Parameters.AddWithValue("@n",Db(f["Notes"]));}
                else if(kind=="Bill"){cmd.Parameters.AddWithValue("@p",int.Parse(V(f,"PatientId")));cmd.Parameters.AddWithValue("@num","CF-"+DateTime.UtcNow.ToString("yyyyMMddHHmmssfff"));cmd.Parameters.AddWithValue("@due",DbDate(f["DueAt"]));cmd.Parameters.AddWithValue("@desc",V(f,"Description"));cmd.Parameters.AddWithValue("@qty",decimal.Parse(V(f,"Quantity")));cmd.Parameters.AddWithValue("@price",decimal.Parse(V(f,"UnitPrice")));}
                else {cmd.Parameters.AddWithValue("@d",int.Parse(V(f,"DoctorId")));cmd.Parameters.AddWithValue("@day",byte.Parse(V(f,"DayOfWeek")));cmd.Parameters.AddWithValue("@start",TimeSpan.Parse(V(f,"StartTime")));cmd.Parameters.AddWithValue("@end",TimeSpan.Parse(V(f,"EndTime")));cmd.Parameters.AddWithValue("@slot",short.Parse(V(f,"SlotMinutes")));}
                cmd.ExecuteNonQuery();
            }
        }
        private static string V(FormCollection f,string key){return (f[key]??"").Trim();}
        private static object Db(string s){return string.IsNullOrWhiteSpace(s)?(object)DBNull.Value:s.Trim();}
        private static object DbDate(string s){DateTime d; return DateTime.TryParse(s,out d)?(object)d.Date:DBNull.Value;}
        private static string Part(string name,int index){var p=(name??"").Trim().Split(new[]{' '},2,StringSplitOptions.RemoveEmptyEntries);return p.Length==0?"":index==0?p[0]:p.Length>1?p[1]:"";}
    }
}
