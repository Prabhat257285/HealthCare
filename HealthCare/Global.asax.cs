using System;
using System.Collections.Generic;
using System.Linq;
using System.Web;
using System.Web.Mvc;
using System.Web.Optimization;
using System.Web.Routing;
using System.Web.Security;

namespace HealthCare
{
    public class MvcApplication : System.Web.HttpApplication
    {
        protected void Application_Start()
        {
            AreaRegistration.RegisterAllAreas();
            FilterConfig.RegisterGlobalFilters(GlobalFilters.Filters);
            RouteConfig.RegisterRoutes(RouteTable.Routes);
            BundleConfig.RegisterBundles(BundleTable.Bundles);
        }

        protected void Application_AuthenticateRequest()
        {
            var cookie = Request.Cookies[FormsAuthentication.FormsCookieName];
            if (cookie == null || string.IsNullOrWhiteSpace(cookie.Value)) return;
            try
            {
                var ticket = FormsAuthentication.Decrypt(cookie.Value);
                if (ticket == null || ticket.Expired) return;
                var identity = new FormsIdentity(ticket);
                var roles = string.IsNullOrWhiteSpace(ticket.UserData) ? new string[0] : ticket.UserData.Split(',');
                Context.User = new System.Security.Principal.GenericPrincipal(identity, roles);
                System.Threading.Thread.CurrentPrincipal = Context.User;
            }
            catch (System.Security.Cryptography.CryptographicException) { }
        }

        protected void Application_EndRequest()
        {
            if (Response.StatusCode == 401 && Context.User != null && Context.User.Identity.IsAuthenticated)
                Response.StatusCode = 403;
        }
    }
}
