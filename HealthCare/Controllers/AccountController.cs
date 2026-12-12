using System;
using System.Web.Mvc;
using System.Web.Security;
using HealthCare.BAL;
using HealthCare.Models;

namespace HealthCare.Controllers
{
    public class AccountController : Controller
    {
        private readonly AuthenticationService _authentication;
        public AccountController() : this(new AuthenticationService()) { }
        public AccountController(AuthenticationService authentication) { _authentication = authentication; }

        [AllowAnonymous] public ActionResult Login(string returnUrl) { ViewBag.ReturnUrl = returnUrl; return View(new LoginViewModel()); }

        [AllowAnonymous] public ActionResult DoctorLogin(string returnUrl) { ViewBag.ReturnUrl = returnUrl; return View("DoctorLogin", new LoginViewModel()); }

        [HttpPost, AllowAnonymous, ValidateAntiForgeryToken]
        public ActionResult Login(LoginViewModel model, string returnUrl)
        {
            return SignIn(model, returnUrl, null, "Login");
        }

        [HttpPost, AllowAnonymous, ValidateAntiForgeryToken]
        public ActionResult DoctorLogin(LoginViewModel model, string returnUrl)
        {
            return SignIn(model, returnUrl, "Doctor", "DoctorLogin");
        }

        private ActionResult SignIn(LoginViewModel model, string returnUrl, string requiredRole, string viewName)
        {
            if (!ModelState.IsValid) { ViewBag.ReturnUrl = returnUrl; return View(viewName, model); }
            try
            {
                var user = _authentication.Authenticate(model.Email, model.Password);
                if (user == null || requiredRole != null && !string.Equals(user.RoleName, requiredRole, StringComparison.Ordinal)) { ModelState.AddModelError("", "The email or password is incorrect, or this account cannot access this sign-in page."); ViewBag.ReturnUrl = returnUrl; return View(viewName, model); }
                var ticket = new FormsAuthenticationTicket(1, user.Email, DateTime.Now, DateTime.Now.AddHours(8), model.RememberMe, user.RoleName ?? "");
                var encrypted = FormsAuthentication.Encrypt(ticket);
                var cookie = new System.Web.HttpCookie(FormsAuthentication.FormsCookieName, encrypted) { HttpOnly = true, Secure = Request.IsSecureConnection, Path = FormsAuthentication.FormsCookiePath };
                if (model.RememberMe) cookie.Expires = ticket.Expiration;
                Response.Cookies.Add(cookie);
                Session["UserId"] = user.UserId; Session["DisplayName"] = user.FirstName + " " + user.LastName;
                if (Url.IsLocalUrl(returnUrl) && CanAccessReturnUrl(user.RoleName, returnUrl)) return Redirect(returnUrl);
                if (user.RoleName == "Admin") return RedirectToAction("Index", "Admin");
                if (user.RoleName == "Doctor") return RedirectToAction("Index", "Doctor");
                return RedirectToAction("Index", "Home");
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("HealthcareDB sign-in failure: {0}", ex);
                ModelState.AddModelError("", "Cannot reach HealthcareDB. Check the SQL Server instance and database connection string, then run Database/HealthcareDB_AllInOne.sql in SSMS. " + ex.Message);
                ViewBag.ReturnUrl = returnUrl; return View(viewName, model);
            }
        }

        private static bool CanAccessReturnUrl(string role, string returnUrl)
        {
            if (string.Equals(role, "Admin", StringComparison.OrdinalIgnoreCase)) return true;
            if (!string.Equals(role, "Doctor", StringComparison.OrdinalIgnoreCase)) return returnUrl.StartsWith("/Home", StringComparison.OrdinalIgnoreCase) || returnUrl.StartsWith("/Account", StringComparison.OrdinalIgnoreCase);
            return returnUrl.StartsWith("/Doctor", StringComparison.OrdinalIgnoreCase) || returnUrl.StartsWith("/Account/Profile", StringComparison.OrdinalIgnoreCase);
        }

        [Authorize, HttpPost, ValidateAntiForgeryToken]
        public ActionResult Logout()
        {
            FormsAuthentication.SignOut(); Session.Clear(); Session.Abandon();
            return RedirectToAction("Login");
        }

        [Authorize, HttpGet]
        public new ActionResult Profile()
        {
            var user = _authentication.GetUser(CurrentUserId());
            if (user == null) return RedirectToAction("Login");
            ViewBag.DisplayName = user.FirstName + " " + user.LastName;
            ViewBag.IsDoctor = User.IsInRole("Doctor");
            return View(new ProfileViewModel { Email = user.Email, FirstName = user.FirstName, LastName = user.LastName });
        }

        [Authorize, HttpPost, ValidateAntiForgeryToken]
        public new ActionResult Profile(ProfileViewModel model)
        {
            var userId = CurrentUserId();
            if (!string.IsNullOrWhiteSpace(model.NewPassword) && string.IsNullOrWhiteSpace(model.CurrentPassword)) ModelState.AddModelError("CurrentPassword", "Enter your current password to set a new password.");
            ViewBag.IsDoctor = User.IsInRole("Doctor");
            if (!ModelState.IsValid) { ViewBag.DisplayName = model.FirstName + " " + model.LastName; return View(model); }
            try
            {
                if (!string.IsNullOrWhiteSpace(model.NewPassword) && !_authentication.ChangePassword(userId, model.CurrentPassword, model.NewPassword))
                {
                    ModelState.AddModelError("CurrentPassword", "The current password is incorrect.");
                    ViewBag.DisplayName = model.FirstName + " " + model.LastName; return View(model);
                }
                if (!_authentication.UpdateProfile(userId, model.Email.Trim(), model.FirstName.Trim(), model.LastName.Trim())) return RedirectToAction("Login");
                Session["DisplayName"] = model.FirstName.Trim() + " " + model.LastName.Trim();
                TempData["Message"] = "Your profile has been updated.";
                return RedirectToAction("Profile");
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("Profile update failed: {0}", ex);
                ModelState.AddModelError("", "Unable to update the profile. The email may already be in use.");
                ViewBag.DisplayName = model.FirstName + " " + model.LastName; return View(model);
            }
        }

        private int CurrentUserId() { return Session["UserId"] is int ? (int)Session["UserId"] : 0; }

        [AllowAnonymous]
        public ActionResult SetupAdmin()
        {
            try
            {
                if (_authentication.HasAnyUsers())
                {
                    TempData["Message"] = "Administrator setup is already complete. Sign in with your existing account.";
                    return RedirectToAction("Login");
                }
                return View(new AdminSetupViewModel());
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("HealthcareDB setup connection failure: {0}", ex);
                ViewBag.DatabaseError = ex.Message;
                ViewBag.DatabaseSetupGuidance = GetDatabaseSetupGuidance(ex);
                return View("DatabaseUnavailable");
            }
        }

        private static string GetDatabaseSetupGuidance(System.Data.SqlClient.SqlException exception)
        {
            // SQL Server 4060 means the server was reached, but the requested database
            // cannot be opened for this login. It is different from an unavailable server.
            foreach (System.Data.SqlClient.SqlError error in exception.Errors)
            {
                if (error.Number == 4060 || error.Number == 916)
                    return "SQL Server is reachable, but the HealthcareDB database is missing or the Windows account running IIS Express does not have access. Run Database/HealthcareDB_AllInOne.sql against this same SQL Server instance, then grant the IIS Express account access to HealthcareDB.";
            }

            return "The application could not open its configured SQL Server connection. Check the SQL Server instance, database name, and permissions for the Windows account running IIS Express.";
        }

        [HttpPost, AllowAnonymous, ValidateAntiForgeryToken]
        public ActionResult SetupAdmin(AdminSetupViewModel model)
        {
            if (!ModelState.IsValid) return View(model);
            try
            {
                if (_authentication.HasAnyUsers())
                {
                    TempData["Message"] = "Administrator setup is already complete. Sign in with your existing account.";
                    return RedirectToAction("Login");
                }
                _authentication.CreateInitialAdmin(model.Email, model.Password, model.FirstName, model.LastName);
                TempData["Message"] = "Administrator created. Sign in to continue.";
                return RedirectToAction("Login");
            }
            catch (InvalidOperationException)
            {
                TempData["Message"] = "Administrator setup has already been completed. Sign in with your existing account.";
                return RedirectToAction("Login");
            }
            catch (System.Data.SqlClient.SqlException) { ModelState.AddModelError("", "Unable to create the administrator. Check the database connection and that the email is unique."); return View(model); }
        }
    }
}
