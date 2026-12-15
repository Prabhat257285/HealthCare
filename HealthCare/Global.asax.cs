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
            LoadLocalGeminiKey();
            AreaRegistration.RegisterAllAreas();
            FilterConfig.RegisterGlobalFilters(GlobalFilters.Filters);
            RouteConfig.RegisterRoutes(RouteTable.Routes);
            BundleConfig.RegisterBundles(BundleTable.Bundles);
        }

        private static void LoadLocalGeminiKey()
        {
            // Read the ignored solution-root .env file for local development.
            // Hosted deployments should set GEMINI_API_KEY in the server environment.
            if (!string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable("GEMINI_API_KEY"))) return;
            var solutionEnv = System.IO.Path.GetFullPath(System.IO.Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "..", "..", ".env"));
            if (!System.IO.File.Exists(solutionEnv)) return;
            foreach (var line in System.IO.File.ReadAllLines(solutionEnv))
            {
                var entry = line.Trim();
                if (entry.StartsWith("GEMINI_API_KEY=", StringComparison.Ordinal))
                {
                    var value = entry.Substring("GEMINI_API_KEY=".Length).Trim().Trim('"', '\'');
                    if (!string.IsNullOrWhiteSpace(value))
                        Environment.SetEnvironmentVariable("GEMINI_API_KEY", value);
                    return;
                }
            }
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
