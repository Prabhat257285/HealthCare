using System.Web.Mvc;
using HealthCare.DAL;

namespace HealthCare.Controllers
{
    [Authorize(Roles = "Doctor")]
    public class DoctorController : Controller
    {
        private readonly DoctorDashboardRepository _repository;
        public DoctorController() : this(new DoctorDashboardRepository()) { }
        public DoctorController(DoctorDashboardRepository repository) { _repository = repository; }

        public ActionResult Index()
        {
            try
            {
                var model = _repository.GetForDoctor(User.Identity.Name);
                if (model == null) return new HttpStatusCodeResult(403, "This account is not linked to an active doctor profile.");
                ViewBag.DisplayName = model.DisplayName;
                ViewBag.IsDoctor = true;
                return View(model);
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("Doctor dashboard load failed: {0}", ex);
                return View("~/Views/Account/DatabaseUnavailable.cshtml");
            }
        }
    }
}
