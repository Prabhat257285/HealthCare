using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;

namespace HealthCare.Models
{
    public class PatientPortalAppointment
    {
        public int AppointmentId { get; set; }
        public DateTime StartsAt { get; set; }
        public DateTime EndsAt { get; set; }
        public string DoctorName { get; set; }
        public string Specialization { get; set; }
        public string Status { get; set; }
        public string Reason { get; set; }
    }

    public class PatientPortalDoctor
    {
        public int DoctorId { get; set; }
        public string Name { get; set; }
        public string Specialization { get; set; }
        public string Department { get; set; }
        public decimal Fee { get; set; }
    }

    public class PatientAppointmentSlot
    {
        public DateTime StartsAt { get; set; }
        public DateTime EndsAt { get; set; }
    }

    public class PatientPortalRecord
    {
        public string Diagnosis { get; set; }
        public string Treatment { get; set; }
        public string DoctorName { get; set; }
        public DateTime RecordedAt { get; set; }
    }

    public class PatientPortalPrescription
    {
        public string Medicine { get; set; }
        public string Strength { get; set; }
        public string Dosage { get; set; }
        public string Frequency { get; set; }
        public short DurationDays { get; set; }
        public string Instructions { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    public class PatientPortalLabReport
    {
        public string TestName { get; set; }
        public DateTime OrderedAt { get; set; }
        public string Status { get; set; }
        public string ResultSummary { get; set; }
    }

    public class PatientPortalBill
    {
        public int BillId { get; set; }
        public string BillNumber { get; set; }
        public DateTime IssuedAt { get; set; }
        public DateTime? DueAt { get; set; }
        public string Status { get; set; }
        public decimal Total { get; set; }
        public decimal Paid { get; set; }
        public decimal Balance { get; set; }
    }

    public class PatientDashboardViewModel
    {
        public string DisplayName { get; set; }
        public int UpcomingCount { get; set; }
        public int RecordCount { get; set; }
        public int PendingLabCount { get; set; }
        public decimal OutstandingBalance { get; set; }
        public PatientPortalAppointment NextAppointment { get; set; }
        public IList<PatientPortalAppointment> Appointments { get; set; }
        public IList<PatientPortalDoctor> Doctors { get; set; }
        public IList<PatientPortalRecord> RecentRecords { get; set; }
        public IList<PatientAppointmentReminder> Reminders { get; set; }
    }

    public class PatientAppointmentReminder
    {
        public Guid Id { get; set; }
        [Required, StringLength(80), Display(Name = "Reminder")]
        public string Title { get; set; }
        [Required, Display(Name = "Remind me at")]
        public DateTime RemindAt { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    public class PatientSectionViewModel
    {
        public string Title { get; set; }
        public string Subtitle { get; set; }
        public IList<PatientPortalAppointment> Appointments { get; set; }
        public IList<PatientPortalRecord> Records { get; set; }
        public IList<PatientPortalPrescription> Prescriptions { get; set; }
        public IList<PatientPortalLabReport> LabReports { get; set; }
        public IList<PatientPortalBill> Bills { get; set; }
    }

    public class PatientBookingViewModel
    {
        [Required, Display(Name = "Doctor")] public int? DoctorId { get; set; }
        [Required, Display(Name = "Date and time")] public DateTime? StartsAt { get; set; }
        [StringLength(500), Display(Name = "What would you like the doctor to know?")] public string Reason { get; set; }
        public IList<PatientPortalDoctor> Doctors { get; set; }
    }
}
