using System.Web.Mvc;
using HealthCare.BAL;

namespace HealthCare.Controllers
{
    [Authorize(Roles = "Admin")]
    public class AdminController : Controller
    {
        private readonly DashboardService _dashboard;
        public AdminController() : this(new DashboardService()) { }
        public AdminController(DashboardService dashboard) { _dashboard = dashboard; }
        public ActionResult Index()
        {
            try { ViewBag.DisplayName = Session["DisplayName"] as string ?? User.Identity.Name; return View(_dashboard.GetAdminDashboard()); }
            catch (System.Data.SqlClient.SqlException) { return View("DatabaseUnavailable"); }
        }
    }
}
