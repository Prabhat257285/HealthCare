using HealthCare.DAL;
using HealthCare.Models;

namespace HealthCare.BAL
{
    public class DashboardService
    {
        private readonly DashboardRepository _repository;
        public DashboardService() : this(new DashboardRepository()) { }
        public DashboardService(DashboardRepository repository) { _repository = repository; }
        public AdminDashboardViewModel GetAdminDashboard() { return _repository.GetAdminDashboard(); }
    }
}
