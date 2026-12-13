using HealthCare.Common;
using HealthCare.DAL;

namespace HealthCare.BAL
{
    public class AuthenticationService
    {
        private readonly UserRepository _users;
        public AuthenticationService() : this(new UserRepository()) { }
        public AuthenticationService(UserRepository users) { _users = users; }

        public LoginUser Authenticate(string email, string password)
        {
            var user = _users.FindForLogin(email);
            if (user == null) return null;
            if (user.IsLocked || !user.IsActive) return null;
            var valid = PasswordHasher.Verify(password, user.PasswordHash, user.PasswordSalt);
            _users.RecordLogin(user.UserId, valid);
            return valid ? user : null;
        }

        public bool HasAnyUsers() { return _users.AnyUsers(); }
        public LoginUser GetUser(int userId) { return _users.FindById(userId); }
        public bool UpdateProfile(int userId, string email, string first, string last) { return _users.UpdateProfile(userId, email, first, last); }
        public bool ChangePassword(int userId, string currentPassword, string newPassword)
        {
            var user = _users.FindById(userId);
            if (user == null || !PasswordHasher.Verify(currentPassword, user.PasswordHash, user.PasswordSalt)) return false;
            string hash, salt; PasswordHasher.CreateHash(newPassword, out hash, out salt);
            _users.UpdatePassword(userId, hash, salt); return true;
        }
        public int CreateInitialAdmin(string email, string password, string first, string last)
        {
            if (_users.AnyUsers()) throw new System.InvalidOperationException("Initial administrator has already been created.");
            string hash, salt; PasswordHasher.CreateHash(password, out hash, out salt);
            return _users.Create(email, hash, salt, first, last, "Admin");
        }

        public LoginUser FindByEmail(string email) { return _users.FindByEmail(email); }
        public LoginUser FindOrCreateGooglePatient(string email, string first, string last)
        {
            return _users.FindOrCreateGooglePatient(email, first, last);
        }
        public void RecordSuccessfulExternalLogin(int userId) { _users.RecordLogin(userId, true); }
    }
}
