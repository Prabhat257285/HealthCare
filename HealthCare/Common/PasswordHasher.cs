using System;
using System.Security.Cryptography;

namespace HealthCare.Common
{
    public static class PasswordHasher
    {
        private const int SaltBytes = 16;
        private const int HashBytes = 32;
        private const int Iterations = 150000;

        public static void CreateHash(string password, out string hash, out string salt)
        {
            var saltBytes = new byte[SaltBytes];
            using (var rng = RandomNumberGenerator.Create()) rng.GetBytes(saltBytes);
            using (var derive = new Rfc2898DeriveBytes(password, saltBytes, Iterations, HashAlgorithmName.SHA256))
                hash = Convert.ToBase64String(derive.GetBytes(HashBytes));
            salt = Convert.ToBase64String(saltBytes);
        }

        public static bool Verify(string password, string hash, string salt)
        {
            try
            {
                var expected = Convert.FromBase64String(hash);
                var saltBytes = Convert.FromBase64String(salt);
                using (var derive = new Rfc2898DeriveBytes(password, saltBytes, Iterations, HashAlgorithmName.SHA256))
                    return FixedTimeEquals(expected, derive.GetBytes(expected.Length));
            }
            catch (FormatException) { return false; }
        }

        private static bool FixedTimeEquals(byte[] left, byte[] right)
        {
            if (left == null || right == null || left.Length != right.Length) return false;
            var difference = 0;
            for (var i = 0; i < left.Length; i++) difference |= left[i] ^ right[i];
            return difference == 0;
        }
    }
}
