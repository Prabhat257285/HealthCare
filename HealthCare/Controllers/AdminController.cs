using System.Web.Mvc;
using HealthCare.BAL;
using HealthCare.DAL;

namespace HealthCare.Controllers
{
    [Authorize(Roles = "Admin")]
    public class AdminController : Controller
    {
        private readonly DashboardService _dashboard;
        public AdminController() : this(new DashboardService()) { }
        public AdminController(DashboardService dashboard) { _dashboard = dashboard; }
        public ActionResult Index(bool refresh = false)
        {
            try
            {
                if (refresh) DashboardRepository.ClearAdminDashboardCache();
                ViewBag.DisplayName = Session["DisplayName"] as string ?? User.Identity.Name;
                return View(_dashboard.GetAdminDashboard());
            }
            catch (System.Data.SqlClient.SqlException) { return View("DatabaseUnavailable"); }
        }
    }
}
