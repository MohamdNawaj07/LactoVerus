import 'dart:math';

/// Service for generating and managing OTP for order approvals
class OTPService {
  static const int OTP_LENGTH = 6;
  static const int OTP_VALIDITY_MINUTES = 15;

  /// Generate a 6-digit OTP
  static String generateOTP() {
    final random = Random();
    final otp = List.generate(OTP_LENGTH, (index) => random.nextInt(10)).join();
    return otp;
  }

  /// Validate OTP (simple string comparison)
  static bool validateOTP(String enteredOTP, String generatedOTP) {
    return enteredOTP.trim() == generatedOTP.trim();
  }

  /// Check if OTP has expired
  static bool isOTPExpired(DateTime generatedTime) {
    final now = DateTime.now();
    final difference = now.difference(generatedTime);
    return difference.inMinutes > OTP_VALIDITY_MINUTES;
  }

  /// Format OTP for display (usually in groups: 012 345)
  static String formatOTPForDisplay(String otp) {
    if (otp.length >= 6) {
      return '${otp.substring(0, 3)} ${otp.substring(3, 6)}';
    }
    return otp;
  }
}
