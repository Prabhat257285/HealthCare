using System.ComponentModel.DataAnnotations;

namespace HealthCare.Models
{
    public class LoginViewModel
    {
        [Required, EmailAddress, StringLength(256)] public string Email { get; set; }
        [Required, DataType(DataType.Password), StringLength(128, MinimumLength = 10)] public string Password { get; set; }
        public bool RememberMe { get; set; }
    }

    public class AdminSetupViewModel
    {
        [Required, EmailAddress, StringLength(256)] public string Email { get; set; }
        [Required, StringLength(128, MinimumLength = 12), DataType(DataType.Password)] public string Password { get; set; }
        [Required, Compare("Password"), DataType(DataType.Password), Display(Name = "Confirm password")] public string ConfirmPassword { get; set; }
        [Required, StringLength(100)] public string FirstName { get; set; }
        [Required, StringLength(100)] public string LastName { get; set; }
    }

    public class ProfileViewModel
    {
        [Required, EmailAddress, StringLength(256)] public string Email { get; set; }
        [Required, StringLength(100)] public string FirstName { get; set; }
        [Required, StringLength(100)] public string LastName { get; set; }
        [DataType(DataType.Password)] public string CurrentPassword { get; set; }
        [StringLength(128, MinimumLength = 12), DataType(DataType.Password)] public string NewPassword { get; set; }
        [Compare("NewPassword"), DataType(DataType.Password), Display(Name = "Confirm new password")] public string ConfirmNewPassword { get; set; }
    }

    public class DashboardStatistics
    {
        public int TotalPatients { get; set; }
        public int TotalDoctors { get; set; }
        public int TotalAppointments { get; set; }
        public int TodaysAppointments { get; set; }
        public decimal MonthlyRevenue { get; set; }
        public int PendingBills { get; set; }
    }

    public class DashboardAppointment
    {
        public int AppointmentId { get; set; }
        public System.DateTime StartsAt { get; set; }
        public string Status { get; set; }
        public string PatientName { get; set; }
        public string DoctorName { get; set; }
        public string Specialization { get; set; }
    }

    public class AdminDashboardViewModel
    {
        public DashboardStatistics Statistics { get; set; }
        public System.Collections.Generic.IList<DashboardAppointment> TodaysAppointments { get; set; }
    }
}
