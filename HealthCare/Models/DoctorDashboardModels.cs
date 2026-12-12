using System;
using System.Collections.Generic;

namespace HealthCare.Models
{
    public class DoctorDashboardAppointment
    {
        public int AppointmentId { get; set; }
        public DateTime StartsAt { get; set; }
        public DateTime EndsAt { get; set; }
        public string PatientName { get; set; }
        public string Status { get; set; }
        public string Reason { get; set; }
    }

    public class DoctorDashboardViewModel
    {
        public string DisplayName { get; set; }
        public string Specialization { get; set; }
        public string DepartmentName { get; set; }
        public int TodayAppointments { get; set; }
        public int UpcomingAppointments { get; set; }
        public int CompletedAppointments { get; set; }
        public IList<DoctorDashboardAppointment> Appointments { get; set; }
    }
}
