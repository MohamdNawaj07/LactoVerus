/// Application constants
class AppConstants {
  // Data Collection Methods
  static const String dataSourceBluetoothTerminal = 'bluetooth_terminal';
  static const String dataSourceManualInput = 'manual_input';
  static const String dataSourceCloudStorage = 'cloud_storage';

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String productsCollection = 'products';
  static const String sensorsCollection = 'sensors';
  static const String manufacturersCollection = 'manufacturers';
  static const String customersCollection = 'customers';
  static const String localVendorsCollection = 'local_vendors';
  static const String distributorsCollection = 'distributors';
  static const String ordersCollection = 'orders';

  // Cloud Storage Paths
  static const String storageProductsPath = 'products';
  static const String storageReportsPath = 'reports';
  static const String storageTestResultsPath = 'test_results';

  // Verification Thresholds
  static const double phMin = 6.5;
  static const double phMax = 6.8;
  static const double temperatureMax = 10.0; // Celsius
  static const double tdsAlertThreshold = 1000.0; // mg/L

  // Verification Status
  static const String statusFresh = 'Fresh';
  static const String statusAdulterated = 'Adulterated';
  static const String statusSpoiled = 'Spoiled';

  // User Roles
  static const String roleAdmin = 'admin';
  static const String roleLocalVendor = 'local_vendor';
  static const String roleCustomer = 'customer';
  static const String roleDistributor = 'distributor';
  static const String roleManufacturer = 'manufacturer';

  // Valid roles list
  static const List<String> validRoles = [
    'admin',
    'manufacturer',
    'distributor',
    'local_vendor',
    'customer',
  ];

  // App Settings
  static const String appName = 'Dairy Auth';
  static const String appVersion = '1.0.0';
  static const Duration apiTimeoutDuration = Duration(seconds: 30);
  static const Duration debounceDelay = Duration(milliseconds: 500);

  // Shared Preferences Keys
  static const String spUserRole = 'user_role';
  static const String spUserId = 'user_id';
  static const String spToken = 'auth_token';
  static const String spBluetoothDevice = 'bluetooth_device';

  // Error Messages
  static const String errorNetworkFailed = 'Network request failed. Please check your connection.';
  static const String errorAuthFailed = 'Authentication failed. Please try again.';
  static const String errorProductNotFound = 'Product not found.';
  static const String errorSensorDataNotAvailable = 'Sensor data is not available.';
  static const String errorInvalidQR = 'Invalid QR code format.';
  static const String errorBluetoothNotConnected = 'Bluetooth device not connected.';

  // Success Messages
  static const String successProductAdded = 'Product added successfully.';
  static const String successLoggedIn = 'Logged in successfully.';
  static const String successLoggedOut = 'Logged out successfully.';
  static const String successDataSaved = 'Data saved to cloud storage successfully.';
}

/// IoT Sensor Data Verification Logic
class VerificationLogic {
  /// Determine product status based on sensor values
  /// Returns: 'Fresh', 'Adulterated', or 'Spoiled'
  static String getVerificationStatus({
    required double ph,
    required double temperature,
    required double tds,
  }) {
    // Check pH range (6.5 - 6.8 = Fresh)
    final isPhFresh = ph >= AppConstants.phMin && ph <= AppConstants.phMax;

    // Check temperature (< 10°C = Safe)
    final isTempSafe = temperature < AppConstants.temperatureMax;

    // Check TDS (High TDS = Adulteration warning)
    final isTdsNormal = tds < AppConstants.tdsAlertThreshold;

    // Logic: All parameters normal = Fresh
    if (isPhFresh && isTempSafe && isTdsNormal) {
      return AppConstants.statusFresh;
    }

    // If temperature is very high or pH is significantly off = Spoiled
    if (temperature > 20 || ph < 6.0 || ph > 7.2) {
      return AppConstants.statusSpoiled;
    }

    // Otherwise = Adulterated
    return AppConstants.statusAdulterated;
  }

  /// Get verification color based on status
  static String getVerificationColor(String status) {
    switch (status) {
      case 'Fresh':
        return '#00B894'; // Green
      case 'Adulterated':
        return '#FDCB6E'; // Yellow
      case 'Spoiled':
        return '#E74C3C'; // Red
      default:
        return '#95A5A6'; // Grey
    }
  }

  /// Get verification icon based on status
  static String getVerificationIcon(String status) {
    switch (status) {
      case 'Fresh':
        return '✓'; // Check mark
      case 'Adulterated':
        return '⚠'; // Warning
      case 'Spoiled':
        return '✗'; // Cross
      default:
        return '?'; // Unknown
    }
  }
}
