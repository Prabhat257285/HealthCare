using System;
using System.Data.SqlClient;
using System.Linq;
using System.Collections.Generic;
using System.Web.Mvc;
using HealthCare.DAL;
using HealthCare.Models;

namespace HealthCare.Controllers
{
    [Authorize(Roles = "Patient")]
    public class PatientController : Controller
    {
        private readonly PatientPortalRepository _repository;
        public PatientController() : this(new PatientPortalRepository()) { }
        public PatientController(PatientPortalRepository repository) { _repository = repository; }

        public ActionResult Index()
        {
            try
            {
                var model = _repository.GetDashboard(User.Identity.Name);
                if (model == null) return new HttpStatusCodeResult(403, "This account is not linked to an active patient profile.");
                model.Reminders = GetReminders();
                PrepareLayout(model.DisplayName, "Patient dashboard");
                return View(model);
            }
            catch (SqlException ex) { return DatabaseError(ex); }
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult AddReminder(PatientAppointmentReminder reminder)
        {
            if (ModelState.IsValid && reminder.RemindAt > DateTime.Now && reminder.RemindAt <= DateTime.Now.AddDays(30))
            {
                var reminders = GetReminders();
                if (reminders.Count < 10)
                {
                    reminder.Id = Guid.NewGuid();
                    reminder.Title = reminder.Title.Trim();
                    reminder.CreatedAt = DateTime.Now;
                    reminders.Add(reminder);
                    Session[ReminderSessionKey] = reminders;
                    TempData["PatientMessage"] = "Reminder saved on this device.";
                }
                else TempData["PatientError"] = "You can keep up to 10 reminders at a time. Remove one to add another.";
            }
            else TempData["PatientError"] = "Enter a reminder and choose a time in the next 30 days.";
            return RedirectToAction("Index");
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult RemoveReminder(Guid id)
        {
            var reminders = GetReminders();
            reminders.RemoveAll(item => item.Id == id);
            Session[ReminderSessionKey] = reminders;
            TempData["PatientMessage"] = "Reminder removed.";
            return RedirectToAction("Index");
        }

        private const string ReminderSessionKey = "Patient.AppointmentReminders";

        private List<PatientAppointmentReminder> GetReminders()
        {
            var reminders = Session[ReminderSessionKey] as List<PatientAppointmentReminder>;
            if (reminders == null)
            {
                reminders = new List<PatientAppointmentReminder>();
                Session[ReminderSessionKey] = reminders;
            }
            reminders.RemoveAll(item => item.RemindAt <= DateTime.Now);
            return reminders.OrderBy(item => item.RemindAt).ToList();
        }

        public ActionResult Appointments() { return Section("appointments"); }
        public ActionResult MedicalRecords() { return Section("records"); }
        public ActionResult Prescriptions() { return Section("prescriptions"); }
        public ActionResult LabReports() { return Section("labs"); }
        public ActionResult Billing() { return Section("bills"); }

        [HttpGet]
        public ActionResult Book(int? doctorId)
        {
            var model = new PatientBookingViewModel { Doctors = _repository.GetDoctors(), StartsAt = DateTime.Now.AddDays(1).Date.AddHours(9), DoctorId = doctorId };
            PrepareLayout(User.Identity.Name, "Book an appointment");
            return View(model);
        }

        [HttpGet]
        public ActionResult Availability(int doctorId, DateTime? date)
        {
            if (!date.HasValue) return Json(new { ok = false, message = "Choose a date to check availability." }, JsonRequestBehavior.AllowGet);
            try
            {
                var day = date.Value.Date;
                var slots = _repository.GetDoctorAvailability(doctorId, day, day.AddDays(1));
                return Json(new { ok = true, slots = slots.Select(s => new { startsAt = s.StartsAt.ToString("HH:mm"), endsAt = s.EndsAt.ToString("HH:mm") }) }, JsonRequestBehavior.AllowGet);
            }
            catch (SqlException ex) { System.Diagnostics.Trace.TraceError("Doctor availability lookup failed: {0}", ex); return new HttpStatusCodeResult(503); }
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult Book(PatientBookingViewModel model)
        {
            model.Doctors = _repository.GetDoctors();
            if (!ModelState.IsValid || !model.StartsAt.HasValue || model.StartsAt.Value <= DateTime.Now.AddMinutes(30))
            {
                if (model.StartsAt.HasValue && model.StartsAt.Value <= DateTime.Now.AddMinutes(30)) ModelState.AddModelError("StartsAt", "Choose a time at least 30 minutes from now.");
                PrepareLayout(User.Identity.Name, "Book an appointment");
                return View(model);
            }
            try
            {
                _repository.CreateAppointment(User.Identity.Name, model.DoctorId.Value, model.StartsAt.Value, model.Reason);
                TempData["PatientMessage"] = "Appointment requested. You can track its status in My appointments.";
                return RedirectToAction("Appointments");
            }
            catch (SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("Patient appointment booking failed: {0}", ex);
                ModelState.AddModelError("", "That time may have just been taken. Choose another time or contact the care team.");
                PrepareLayout(User.Identity.Name, "Book an appointment");
                return View(model);
            }
        }

        [HttpPost, ValidateAntiForgeryToken]
        public ActionResult CancelAppointment(int id)
        {
            try
            {
                var cancelled = _repository.CancelAppointment(User.Identity.Name, id);
                TempData[cancelled ? "PatientMessage" : "PatientError"] = cancelled ? "Appointment cancelled." : "This appointment cannot be cancelled online.";
            }
            catch (SqlException ex) { System.Diagnostics.Trace.TraceError("Patient appointment cancellation failed: {0}", ex); TempData["PatientError"] = "Unable to cancel this appointment right now."; }
            return RedirectToAction("Appointments");
        }

        private ActionResult Section(string section)
        {
            try
            {
                var model = _repository.GetSection(User.Identity.Name, section);
                if (model == null || string.IsNullOrEmpty(model.Title)) return HttpNotFound();
                PrepareLayout(User.Identity.Name, model.Title);
                return View("Section", model);
            }
            catch (SqlException ex) { return DatabaseError(ex); }
        }

        private void PrepareLayout(string displayName, string title)
        {
            ViewBag.Title = title; ViewBag.DisplayName = displayName; ViewBag.IsPatient = true; ViewBag.IsDoctor = false;
        }

        private ActionResult DatabaseError(SqlException ex)
        {
            System.Diagnostics.Trace.TraceError("Patient portal database request failed: {0}", ex);
            ViewBag.Title = "Patient portal"; ViewBag.DisplayName = User.Identity.Name; ViewBag.IsPatient = true;
            return View("~/Views/Account/DatabaseUnavailable.cshtml");
        }
    }
}
