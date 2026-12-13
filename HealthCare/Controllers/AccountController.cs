using System;
using System.Web.Mvc;
using System.Web.Security;
using System.Net;
using System.Web.Script.Serialization;
using System.Configuration;
using System.Web;
using HealthCare.BAL;
using HealthCare.Models;

namespace HealthCare.Controllers
{
    public class AccountController : Controller
    {
        private readonly AuthenticationService _authentication;
        public AccountController() : this(new AuthenticationService()) { }
        public AccountController(AuthenticationService authentication) { _authentication = authentication; }

        [AllowAnonymous] public ActionResult Login(string returnUrl) { ViewBag.ReturnUrl = returnUrl; ViewBag.GoogleEnabled = GoogleEnabled(); return View(new LoginViewModel()); }

        [AllowAnonymous] public ActionResult DoctorLogin(string returnUrl) { ViewBag.ReturnUrl = returnUrl; return View("DoctorLogin", new LoginViewModel()); }

        [AllowAnonymous] public ActionResult PatientLogin(string returnUrl) { ViewBag.ReturnUrl = returnUrl; ViewBag.GoogleEnabled = GoogleEnabled(); return View(new LoginViewModel()); }

        [HttpPost, AllowAnonymous, ValidateAntiForgeryToken]
        public ActionResult PatientLogin(LoginViewModel model, string returnUrl)
        {
            return SignIn(model, returnUrl, "Patient", "PatientLogin");
        }

        [AllowAnonymous] public ActionResult PatientSignup() { return View(new PatientSignupViewModel()); }

        [HttpPost, AllowAnonymous, ValidateAntiForgeryToken]
        public ActionResult PatientSignup(PatientSignupViewModel model)
        {
            if (!ModelState.IsValid) return View(model);
            try
            {
                _authentication.RegisterPatient(model.Email.Trim(), model.Password, model.FirstName.Trim(), model.LastName.Trim(), model.Phone);
                TempData["Message"] = "Your patient account is ready. Sign in to continue.";
                return RedirectToAction("PatientLogin");
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("Patient signup failed: {0}", ex);
                ModelState.AddModelError("", ex.Number == 2627 || ex.Number == 2601 ? "An account already uses this email address." : "Unable to create your account. Please check the database setup and try again.");
                return View(model);
            }
        }

        [AllowAnonymous] public ActionResult DoctorSignup() { return View(new DoctorSignupViewModel()); }

        [HttpPost, AllowAnonymous, ValidateAntiForgeryToken]
        public ActionResult DoctorSignup(DoctorSignupViewModel model)
        {
            if (!ModelState.IsValid) return View(model);
            try
            {
                _authentication.RegisterDoctor(model.Email.Trim(), model.Password, model.FirstName.Trim(), model.LastName.Trim(), model.Phone,
                    model.LicenseNumber.Trim(), model.Specialization.Trim(), model.Biography);
                TempData["Message"] = "Your registration was submitted. An administrator must verify and activate your clinician profile before portal access.";
                return RedirectToAction("DoctorLogin");
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("Doctor signup failed: {0}", ex);
                if (ex.Number == 2627 || ex.Number == 2601) ModelState.AddModelError("", "An account already uses this email or professional license number.");
                else ModelState.AddModelError("", "Unable to submit your registration. Please check the database setup and try again.");
                return View(model);
            }
        }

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

        [AllowAnonymous, HttpGet]
        public ActionResult GoogleLogin(string returnUrl)
        {
            if (!GoogleEnabled()) return new HttpStatusCodeResult(503, "Google sign-in is not configured.");
            var state = Guid.NewGuid().ToString("N");
            Session["GoogleOAuthState"] = state;
            Session["GoogleReturnUrl"] = Url.IsLocalUrl(returnUrl) ? returnUrl : null;
            var callback = GoogleCallbackUrl();
            var url = "https://accounts.google.com/o/oauth2/v2/auth?client_id=" + HttpUtility.UrlEncode(ConfigurationManager.AppSettings["GoogleOAuth:ClientId"])
                + "&redirect_uri=" + HttpUtility.UrlEncode(callback) + "&response_type=code&scope=" + HttpUtility.UrlEncode("openid email profile")
                + "&state=" + HttpUtility.UrlEncode(state) + "&prompt=select_account";
            return Redirect(url);
        }

        [AllowAnonymous, HttpGet]
        public ActionResult GoogleCallback(string code, string state, string error)
        {
            if (!string.IsNullOrEmpty(error)) { TempData["Message"] = "Google sign-in was cancelled."; return RedirectToAction("Login"); }
            var expectedState = Session["GoogleOAuthState"] as string;
            Session.Remove("GoogleOAuthState");
            if (string.IsNullOrWhiteSpace(expectedState) || !FixedTimeEquals(expectedState, state)) return new HttpStatusCodeResult(400, "Invalid OAuth state.");
            if (string.IsNullOrWhiteSpace(code) || !GoogleEnabled()) return new HttpStatusCodeResult(400, "Invalid OAuth response.");
            try
            {
                var callback = GoogleCallbackUrl();
                var tokenData = PostForm("https://oauth2.googleapis.com/token", new System.Collections.Specialized.NameValueCollection {
                    { "code", code }, { "client_id", ConfigurationManager.AppSettings["GoogleOAuth:ClientId"] },
                    { "client_secret", ConfigurationManager.AppSettings["GoogleOAuth:ClientSecret"] }, { "redirect_uri", callback }, { "grant_type", "authorization_code" }
                });
                var token = new JavaScriptSerializer().Deserialize<GoogleTokenResponse>(tokenData);
                if (token == null || string.IsNullOrWhiteSpace(token.id_token)) throw new InvalidOperationException("Google did not return an identity token.");
                string tokenInfo;
                using (var googleClient = new WebClient()) tokenInfo = googleClient.DownloadString("https://oauth2.googleapis.com/tokeninfo?id_token=" + HttpUtility.UrlEncode(token.id_token));
                var identity = new JavaScriptSerializer().Deserialize<GoogleIdentity>(tokenInfo);
                if (identity == null || identity.aud != ConfigurationManager.AppSettings["GoogleOAuth:ClientId"] || identity.email_verified != "true" || string.IsNullOrWhiteSpace(identity.email))
                    throw new InvalidOperationException("Google identity could not be verified.");
                var user = _authentication.FindOrCreateGooglePatient(identity.email, identity.given_name ?? "Google", identity.family_name ?? "User");
                if (user == null || !user.IsActive || user.IsLocked || !string.Equals(user.RoleName, "Patient", StringComparison.OrdinalIgnoreCase))
                {
                    TempData["Message"] = "This Google account is not enabled for patient sign-in. Use your staff sign-in page.";
                    return RedirectToAction("Login");
                }
                _authentication.RecordSuccessfulExternalLogin(user.UserId);
                IssueAuthenticationCookie(user, false);
                var returnUrl = Session["GoogleReturnUrl"] as string; Session.Remove("GoogleReturnUrl");
                if (Url.IsLocalUrl(returnUrl) && CanAccessReturnUrl(user.RoleName, returnUrl)) return Redirect(returnUrl);
                return RedirectToAction("Index", "Patient");
            }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("Google sign-in failed: {0}", ex);
                TempData["Message"] = "Google sign-in could not be completed. Try again or use your email and password.";
                return RedirectToAction("Login");
            }
        }

        private sealed class GoogleTokenResponse { public string id_token { get; set; } }
        private sealed class GoogleIdentity { public string aud { get; set; } public string email { get; set; } public string email_verified { get; set; } public string given_name { get; set; } public string family_name { get; set; } }
        private static bool GoogleEnabled() { return !string.IsNullOrWhiteSpace(ConfigurationManager.AppSettings["GoogleOAuth:ClientId"]) && !string.IsNullOrWhiteSpace(ConfigurationManager.AppSettings["GoogleOAuth:ClientSecret"]); }
        private string GoogleCallbackUrl() { var configured = ConfigurationManager.AppSettings["GoogleOAuth:RedirectUri"]; return string.IsNullOrWhiteSpace(configured) ? Url.Action("GoogleCallback", "Account", null, Request.Url.Scheme) : configured; }
        private static bool FixedTimeEquals(string left, string right) { if (left == null || right == null || left.Length != right.Length) return false; var diff=0; for(var i=0;i<left.Length;i++) diff |= left[i]^right[i]; return diff==0; }
        private static string PostForm(string endpoint, System.Collections.Specialized.NameValueCollection form)
        {
            using (var client = new WebClient()) { client.Headers[HttpRequestHeader.ContentType] = "application/x-www-form-urlencoded"; var pairs = new System.Collections.Generic.List<string>(); foreach (string key in form.AllKeys) pairs.Add(HttpUtility.UrlEncode(key) + "=" + HttpUtility.UrlEncode(form[key])); return client.UploadString(endpoint, "POST", string.Join("&", pairs)); }
        }

        private ActionResult SignIn(LoginViewModel model, string returnUrl, string requiredRole, string viewName)
        {
            if (!ModelState.IsValid) { ViewBag.ReturnUrl = returnUrl; return View(viewName, model); }
            try
            {
                var user = _authentication.Authenticate(model.Email, model.Password);
                if (user == null || requiredRole != null && !string.Equals(user.RoleName, requiredRole, StringComparison.Ordinal)) { ModelState.AddModelError("", "The email or password is incorrect, or this account cannot access this sign-in page."); ViewBag.ReturnUrl = returnUrl; return View(viewName, model); }
                if (string.Equals(user.RoleName, "Doctor", StringComparison.OrdinalIgnoreCase) && !_authentication.IsActiveDoctor(user.UserId))
                {
                    ModelState.AddModelError("", "Your clinician registration is awaiting administrator verification. You can sign in after your profile is activated.");
                    ViewBag.ReturnUrl = returnUrl; return View(viewName, model);
                }
                IssueAuthenticationCookie(user, model.RememberMe);
                if (Url.IsLocalUrl(returnUrl) && CanAccessReturnUrl(user.RoleName, returnUrl)) return Redirect(returnUrl);
                if (user.RoleName == "Admin") return RedirectToAction("Index", "Admin");
                if (user.RoleName == "Doctor") return RedirectToAction("Index", "Doctor");
                if (user.RoleName == "Patient") return RedirectToAction("Index", "Patient");
                return RedirectToAction("Index", "Home");
            }
            catch (System.Data.SqlClient.SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("HealthcareDB sign-in failure: {0}", ex);
                ModelState.AddModelError("", "Cannot reach HealthcareDB. Check the SQL Server instance and database connection string, then run Database/HealthcareDB_AllInOne.sql in SSMS. " + ex.Message);
                ViewBag.ReturnUrl = returnUrl; return View(viewName, model);
            }
        }

        private void IssueAuthenticationCookie(HealthCare.DAL.LoginUser user, bool rememberMe)
        {
            var ticket = new FormsAuthenticationTicket(1, user.Email, DateTime.Now, DateTime.Now.AddHours(8), rememberMe, user.RoleName ?? "");
            var cookie = new System.Web.HttpCookie(FormsAuthentication.FormsCookieName, FormsAuthentication.Encrypt(ticket)) { HttpOnly=true, Secure=Request.IsSecureConnection, Path=FormsAuthentication.FormsCookiePath, SameSite=System.Web.SameSiteMode.Lax };
            if (rememberMe) cookie.Expires=ticket.Expiration;
            Response.Cookies.Add(cookie);
            Session.Clear();
            var context = System.Web.HttpContext.Current;
            System.Web.SessionState.SessionIDManager sessionManager = new System.Web.SessionState.SessionIDManager();
            var newSessionId = sessionManager.CreateSessionID(context);
            bool redirected, cookieAdded;
            sessionManager.SaveSessionID(context, newSessionId, out redirected, out cookieAdded);
            Session["UserId"] = user.UserId; Session["DisplayName"] = user.FirstName + " " + user.LastName;
        }

        private static bool CanAccessReturnUrl(string role, string returnUrl)
        {
            if (string.Equals(role, "Admin", StringComparison.OrdinalIgnoreCase)) return true;
            if (string.Equals(role, "Patient", StringComparison.OrdinalIgnoreCase)) return returnUrl.StartsWith("/Patient", StringComparison.OrdinalIgnoreCase) || returnUrl.StartsWith("/HealthChat", StringComparison.OrdinalIgnoreCase) || returnUrl.StartsWith("/Account", StringComparison.OrdinalIgnoreCase);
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
            ViewBag.IsPatient = User.IsInRole("Patient");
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
                if (User != null && User.Identity.IsAuthenticated) return new HttpStatusCodeResult(403);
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
                if (User != null && User.Identity.IsAuthenticated) return new HttpStatusCodeResult(403);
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
