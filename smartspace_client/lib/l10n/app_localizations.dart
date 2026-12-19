import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Space'**
  String get appTitle;

  /// No description provided for @actionView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get actionView;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get login;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember me'**
  String get rememberMe;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcome;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @vietnamese.
  ///
  /// In en, this message translates to:
  /// **'Vietnamese'**
  String get vietnamese;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @smartSpaceAppName.
  ///
  /// In en, this message translates to:
  /// **'Smart Space'**
  String get smartSpaceAppName;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @signInToContinue.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue using Smart Space.'**
  String get signInToContinue;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @orContinueWith.
  ///
  /// In en, this message translates to:
  /// **'or continue with'**
  String get orContinueWith;

  /// No description provided for @googleLogin.
  ///
  /// In en, this message translates to:
  /// **'Google Login'**
  String get googleLogin;

  /// No description provided for @areYouNewUser.
  ///
  /// In en, this message translates to:
  /// **'Are you new user?'**
  String get areYouNewUser;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'A better space starts with you.'**
  String get splashTagline;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'loading...'**
  String get loading;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get registerTitle;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @continueText.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueText;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterEmail;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get emailRequired;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Invalid email format'**
  String get invalidEmail;

  /// No description provided for @otp.
  ///
  /// In en, this message translates to:
  /// **'OTP Code'**
  String get otp;

  /// No description provided for @enterOtp.
  ///
  /// In en, this message translates to:
  /// **'Enter OTP code'**
  String get enterOtp;

  /// No description provided for @otpRequired.
  ///
  /// In en, this message translates to:
  /// **'OTP is required'**
  String get otpRequired;

  /// No description provided for @otpSentTo.
  ///
  /// In en, this message translates to:
  /// **'OTP has been sent to your email'**
  String get otpSentTo;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get enterPassword;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get passwordRequired;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @connectionUnstable.
  ///
  /// In en, this message translates to:
  /// **'Service is currently unstable, please try again later.'**
  String get connectionUnstable;

  /// No description provided for @completeProfile.
  ///
  /// In en, this message translates to:
  /// **'Complete Profile'**
  String get completeProfile;

  /// No description provided for @fullname.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullname;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phone;

  /// No description provided for @avatar.
  ///
  /// In en, this message translates to:
  /// **'Avatar (Optional)'**
  String get avatar;

  /// No description provided for @fullnameRequired.
  ///
  /// In en, this message translates to:
  /// **'Full name is required'**
  String get fullnameRequired;

  /// No description provided for @phoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Phone number is required'**
  String get phoneRequired;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @selectImage.
  ///
  /// In en, this message translates to:
  /// **'Select Image'**
  String get selectImage;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @registerSuccess.
  ///
  /// In en, this message translates to:
  /// **'Registration successful!'**
  String get registerSuccess;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @emailTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s your email address?'**
  String get emailTitle;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get otpTitle;

  /// No description provided for @passwordTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a password'**
  String get passwordTitle;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us about yourself'**
  String get profileTitle;

  /// No description provided for @selectAvatar.
  ///
  /// In en, this message translates to:
  /// **'Select avatar'**
  String get selectAvatar;

  /// No description provided for @pleaseEnterEmailAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter email and password'**
  String get pleaseEnterEmailAndPassword;

  /// No description provided for @pleaseEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter email'**
  String get pleaseEnterEmail;

  /// No description provided for @pleaseEnterOTP.
  ///
  /// In en, this message translates to:
  /// **'Please enter OTP'**
  String get pleaseEnterOTP;

  /// No description provided for @pleaseEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter password'**
  String get pleaseEnterPassword;

  /// No description provided for @pleaseEnterFullName.
  ///
  /// In en, this message translates to:
  /// **'Please enter full name'**
  String get pleaseEnterFullName;

  /// No description provided for @pleaseEnterPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter phone number'**
  String get pleaseEnterPhoneNumber;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @otpSentSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'OTP sent successfully'**
  String get otpSentSuccessfully;

  /// No description provided for @passwordResetSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Password reset successfully'**
  String get passwordResetSuccessfully;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email to receive an OTP'**
  String get forgotPasswordSubtitle;

  /// No description provided for @pleaseEnterConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter confirm password'**
  String get pleaseEnterConfirmPassword;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @createReport.
  ///
  /// In en, this message translates to:
  /// **'Create report'**
  String get createReport;

  /// No description provided for @subTitleCreateReport.
  ///
  /// In en, this message translates to:
  /// **'Report security and environmental issues'**
  String get subTitleCreateReport;

  /// No description provided for @myReports.
  ///
  /// In en, this message translates to:
  /// **'My reports'**
  String get myReports;

  /// No description provided for @totalReports.
  ///
  /// In en, this message translates to:
  /// **'Total Reports'**
  String get totalReports;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @older.
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get older;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @help.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// No description provided for @aboutApp.
  ///
  /// In en, this message translates to:
  /// **'About app'**
  String get aboutApp;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @recentReports.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentReports;

  /// No description provided for @noReportsYet.
  ///
  /// In en, this message translates to:
  /// **'No reports yet'**
  String get noReportsYet;

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @dangerousReports.
  ///
  /// In en, this message translates to:
  /// **'Dangerous'**
  String get dangerousReports;

  /// No description provided for @map.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get map;

  /// No description provided for @news.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get news;

  /// No description provided for @newsDetail.
  ///
  /// In en, this message translates to:
  /// **'News Detail'**
  String get newsDetail;

  /// No description provided for @newsNotFound.
  ///
  /// In en, this message translates to:
  /// **'News not found'**
  String get newsNotFound;

  /// No description provided for @targetAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get targetAdmin;

  /// No description provided for @instructions.
  ///
  /// In en, this message translates to:
  /// **'Instructions'**
  String get instructions;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @dangerous.
  ///
  /// In en, this message translates to:
  /// **'DANGEROUS'**
  String get dangerous;

  /// No description provided for @distanceFromYou.
  ///
  /// In en, this message translates to:
  /// **'{distance} km away'**
  String distanceFromYou(Object distance);

  /// No description provided for @unitMeter.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get unitMeter;

  /// No description provided for @unitKilometer.
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get unitKilometer;

  /// No description provided for @searchPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get searchPlaceholder;

  /// No description provided for @reportStatusProcessed.
  ///
  /// In en, this message translates to:
  /// **'Processed'**
  String get reportStatusProcessed;

  /// No description provided for @reportStatusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get reportStatusProcessing;

  /// No description provided for @reportStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get reportStatusPending;

  /// No description provided for @reportStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get reportStatusRejected;

  /// No description provided for @reportStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get reportStatusUnknown;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpired;

  /// No description provided for @sessionRevokedOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'You have been signed out of this device from another device.'**
  String get sessionRevokedOnThisDevice;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @accountSection.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSection;

  /// No description provided for @shareHistory.
  ///
  /// In en, this message translates to:
  /// **'Share History'**
  String get shareHistory;

  /// No description provided for @loginSettings.
  ///
  /// In en, this message translates to:
  /// **'Login Settings'**
  String get loginSettings;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @manageDevices.
  ///
  /// In en, this message translates to:
  /// **'Manage Devices'**
  String get manageDevices;

  /// No description provided for @notificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification Settings'**
  String get notificationSettings;

  /// No description provided for @appSection.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get appSection;

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App Version'**
  String get appVersion;

  /// No description provided for @supportSection.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get supportSection;

  /// No description provided for @supportHotline.
  ///
  /// In en, this message translates to:
  /// **'Support Hotline'**
  String get supportHotline;

  /// No description provided for @userGuide.
  ///
  /// In en, this message translates to:
  /// **'User Guide'**
  String get userGuide;

  /// No description provided for @faq.
  ///
  /// In en, this message translates to:
  /// **'FAQ'**
  String get faq;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out?'**
  String get logoutConfirmMessage;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePasswordTitle;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get currentPassword;

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get confirmNewPassword;

  /// No description provided for @enterInfo.
  ///
  /// In en, this message translates to:
  /// **'Enter information'**
  String get enterInfo;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @pleaseEnterCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter current password'**
  String get pleaseEnterCurrentPassword;

  /// No description provided for @pleaseEnterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter new password'**
  String get pleaseEnterNewPassword;

  /// No description provided for @passwordRequirementsNotMet.
  ///
  /// In en, this message translates to:
  /// **'Password does not meet requirements'**
  String get passwordRequirementsNotMet;

  /// No description provided for @changePasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully'**
  String get changePasswordSuccess;

  /// No description provided for @changePasswordFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to change password'**
  String get changePasswordFailed;

  /// No description provided for @passwordReqLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be 8-20 characters'**
  String get passwordReqLength;

  /// No description provided for @passwordReqMixed.
  ///
  /// In en, this message translates to:
  /// **'Include numbers, uppercase, lowercase'**
  String get passwordReqMixed;

  /// No description provided for @passwordReqSpecial.
  ///
  /// In en, this message translates to:
  /// **'Include at least one special character !@#\$^()_'**
  String get passwordReqSpecial;

  /// No description provided for @loggedInDevices.
  ///
  /// In en, this message translates to:
  /// **'Logged in devices'**
  String get loggedInDevices;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get thisDevice;

  /// No description provided for @activeNow.
  ///
  /// In en, this message translates to:
  /// **'Active now'**
  String get activeNow;

  /// No description provided for @logoutDevice.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logoutDevice;

  /// No description provided for @logoutDeviceConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Logout from device?'**
  String get logoutDeviceConfirmTitle;

  /// No description provided for @logoutDeviceConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The session on \"{deviceName}\" will be ended.'**
  String logoutDeviceConfirmMessage(String deviceName);

  /// No description provided for @logoutAllOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'Logout all other devices'**
  String get logoutAllOtherDevices;

  /// No description provided for @logoutAllConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Logout all other devices?'**
  String get logoutAllConfirmTitle;

  /// No description provided for @logoutAllConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'All sessions except this device will be ended.'**
  String get logoutAllConfirmMessage;

  /// No description provided for @noOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'No other devices logged in.'**
  String get noOtherDevices;

  /// No description provided for @deviceLogoutSuccess.
  ///
  /// In en, this message translates to:
  /// **'Device logged out.'**
  String get deviceLogoutSuccess;

  /// No description provided for @allDevicesLogoutSuccess.
  ///
  /// In en, this message translates to:
  /// **'All other devices logged out.'**
  String get allDevicesLogoutSuccess;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of Birth'**
  String get dateOfBirth;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get genderFemale;

  /// No description provided for @genderOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get genderOther;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @profileUpdateSuccess.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully'**
  String get profileUpdateSuccess;

  /// No description provided for @profileUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update profile'**
  String get profileUpdateFailed;

  /// No description provided for @changeAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get changeAvatar;

  /// No description provided for @optionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optionalLabel;

  /// No description provided for @requiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredLabel;

  /// No description provided for @genderOtherConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to select \"Other\" as your gender?'**
  String get genderOtherConfirmMessage;

  /// No description provided for @dateOfBirthEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your date of birth is empty'**
  String get dateOfBirthEmptyTitle;

  /// No description provided for @dateOfBirthEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to continue? You can add your date of birth in the settings.'**
  String get dateOfBirthEmptyMessage;

  /// No description provided for @createReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Report'**
  String get createReportTitle;

  /// No description provided for @reportTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title *'**
  String get reportTitleLabel;

  /// No description provided for @reportDescLabel.
  ///
  /// In en, this message translates to:
  /// **'Description *'**
  String get reportDescLabel;

  /// No description provided for @reportAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get reportAddressLabel;

  /// No description provided for @reportLocationDescLabel.
  ///
  /// In en, this message translates to:
  /// **'Location Description'**
  String get reportLocationDescLabel;

  /// No description provided for @reportAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Send anonymously'**
  String get reportAnonymous;

  /// No description provided for @submitReport.
  ///
  /// In en, this message translates to:
  /// **'Submit Report'**
  String get submitReport;

  /// No description provided for @pickImage.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get pickImage;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @reloadLocation.
  ///
  /// In en, this message translates to:
  /// **'Reload Location'**
  String get reloadLocation;

  /// No description provided for @maxImagesError.
  ///
  /// In en, this message translates to:
  /// **'Max 10 images allowed'**
  String get maxImagesError;

  /// No description provided for @requiredFieldError.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get requiredFieldError;

  /// No description provided for @uploadingReport.
  ///
  /// In en, this message translates to:
  /// **'Uploading report, please do not close the app...'**
  String get uploadingReport;

  /// No description provided for @locationServicesDisabled.
  ///
  /// In en, this message translates to:
  /// **'Location services are disabled.'**
  String get locationServicesDisabled;

  /// No description provided for @locationPermissionsDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permissions are denied.'**
  String get locationPermissionsDenied;

  /// No description provided for @locationPermissionsPermanentlyDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permissions are permanently denied.'**
  String get locationPermissionsPermanentlyDenied;

  /// No description provided for @uploadingImageProgress.
  ///
  /// In en, this message translates to:
  /// **'Uploading image... ({current}/{total})'**
  String uploadingImageProgress(Object current, Object total);

  /// No description provided for @uploadingImage.
  ///
  /// In en, this message translates to:
  /// **'Uploading image'**
  String get uploadingImage;

  /// No description provided for @imageProgress.
  ///
  /// In en, this message translates to:
  /// **'Image {current}/{total}'**
  String imageProgress(Object current, Object total);

  /// No description provided for @creatingReportSystem.
  ///
  /// In en, this message translates to:
  /// **'Creating report...'**
  String get creatingReportSystem;

  /// No description provided for @almostDone.
  ///
  /// In en, this message translates to:
  /// **'Almost done'**
  String get almostDone;

  /// No description provided for @creatingReportOnSystem.
  ///
  /// In en, this message translates to:
  /// **'Creating report on the system...'**
  String get creatingReportOnSystem;

  /// No description provided for @createReportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Create report successfully!'**
  String get createReportSuccess;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @reportRecorded.
  ///
  /// In en, this message translates to:
  /// **'Your report has been recorded.'**
  String get reportRecorded;

  /// No description provided for @errorString.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorString(Object error);

  /// No description provided for @errorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorPrefix;

  /// No description provided for @cannotCreateReportError.
  ///
  /// In en, this message translates to:
  /// **'Cannot create report: {error}'**
  String cannotCreateReportError(Object error);

  /// No description provided for @errorOccurredSendingReport.
  ///
  /// In en, this message translates to:
  /// **'An error occurred while sending report: {error}'**
  String errorOccurredSendingReport(Object error);

  /// No description provided for @sendingReportProgress.
  ///
  /// In en, this message translates to:
  /// **'Sending report... ({current}/{total})'**
  String sendingReportProgress(Object current, Object total);

  /// No description provided for @navigateToReport.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get navigateToReport;

  /// No description provided for @viewDetail.
  ///
  /// In en, this message translates to:
  /// **'View Detail'**
  String get viewDetail;

  /// No description provided for @myLocation.
  ///
  /// In en, this message translates to:
  /// **'My Location'**
  String get myLocation;

  /// No description provided for @filterReports.
  ///
  /// In en, this message translates to:
  /// **'Filter Reports'**
  String get filterReports;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @calculatingDistance.
  ///
  /// In en, this message translates to:
  /// **'Calculating distance...'**
  String get calculatingDistance;

  /// No description provided for @reportDetails.
  ///
  /// In en, this message translates to:
  /// **'Report Details'**
  String get reportDetails;

  /// No description provided for @turnOnLocationToViewDistance.
  ///
  /// In en, this message translates to:
  /// **'Turn on location to view the distance from the incident to your location'**
  String get turnOnLocationToViewDistance;

  /// No description provided for @openInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInGoogleMaps;

  /// No description provided for @createdAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Created at'**
  String get createdAtLabel;

  /// No description provided for @statusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get statusLabel;

  /// No description provided for @severityLabel.
  ///
  /// In en, this message translates to:
  /// **'Severity'**
  String get severityLabel;

  /// No description provided for @severityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get severityLow;

  /// No description provided for @severityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get severityMedium;

  /// No description provided for @severityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get severityHigh;

  /// No description provided for @severityCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get severityCritical;

  /// No description provided for @locationServiceDisabledError.
  ///
  /// In en, this message translates to:
  /// **'Please enable location services on your device'**
  String get locationServiceDisabledError;

  /// No description provided for @locationPermissionDeniedForeverError.
  ///
  /// In en, this message translates to:
  /// **'Location permissions are permanently denied, please go to settings to enable'**
  String get locationPermissionDeniedForeverError;

  /// No description provided for @cannotOpenGoogleMapsError.
  ///
  /// In en, this message translates to:
  /// **'Cannot open Google Maps'**
  String get cannotOpenGoogleMapsError;

  /// No description provided for @errorOccurred.
  ///
  /// In en, this message translates to:
  /// **'An error occurred:\n{error}'**
  String errorOccurred(Object error);

  /// No description provided for @retryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryButton;

  /// No description provided for @minuteAgo.
  ///
  /// In en, this message translates to:
  /// **'m ago'**
  String get minuteAgo;

  /// No description provided for @hourAgo.
  ///
  /// In en, this message translates to:
  /// **'h ago'**
  String get hourAgo;

  /// No description provided for @dayAgo.
  ///
  /// In en, this message translates to:
  /// **'d ago'**
  String get dayAgo;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @routeHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get routeHome;

  /// No description provided for @routeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get routeSettings;

  /// No description provided for @routeMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get routeMap;

  /// No description provided for @routeCreateReport.
  ///
  /// In en, this message translates to:
  /// **'Create Report'**
  String get routeCreateReport;

  /// No description provided for @routeMyReports.
  ///
  /// In en, this message translates to:
  /// **'My Reports'**
  String get routeMyReports;

  /// No description provided for @routeEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get routeEditProfile;

  /// No description provided for @routeChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get routeChangePassword;

  /// No description provided for @routeManageDevices.
  ///
  /// In en, this message translates to:
  /// **'Manage Devices'**
  String get routeManageDevices;

  /// No description provided for @routeNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get routeNotifications;

  /// No description provided for @markAllAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get markAllAsRead;

  /// No description provided for @emptyNotification.
  ///
  /// In en, this message translates to:
  /// **'You have no notifications.'**
  String get emptyNotification;

  /// No description provided for @unread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get unread;

  /// No description provided for @assignedStaff.
  ///
  /// In en, this message translates to:
  /// **'Assigned Staff'**
  String get assignedStaff;

  /// No description provided for @routeCommunityFeed.
  ///
  /// In en, this message translates to:
  /// **'All report'**
  String get routeCommunityFeed;

  /// No description provided for @feedTabLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get feedTabLatest;

  /// No description provided for @feedTabNearby.
  ///
  /// In en, this message translates to:
  /// **'Near me'**
  String get feedTabNearby;

  /// No description provided for @feedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No community reports yet'**
  String get feedEmpty;

  /// No description provided for @feedAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Anonymous user'**
  String get feedAnonymous;

  /// No description provided for @feedSeeMore.
  ///
  /// In en, this message translates to:
  /// **'See more'**
  String get feedSeeMore;

  /// No description provided for @feedTimelineSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get feedTimelineSubmitted;

  /// No description provided for @feedTimelineProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get feedTimelineProcessing;

  /// No description provided for @feedTimelineDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get feedTimelineDone;

  /// No description provided for @feedShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get feedShare;

  /// No description provided for @feedViewOnMap.
  ///
  /// In en, this message translates to:
  /// **'View map'**
  String get feedViewOnMap;

  /// No description provided for @feedCopiedLink.
  ///
  /// In en, this message translates to:
  /// **'Report info copied to clipboard'**
  String get feedCopiedLink;

  /// No description provided for @feedPhotosCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String feedPhotosCount(int count);

  /// No description provided for @reviewReport.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get reviewReport;

  /// No description provided for @reviewQuestion.
  ///
  /// In en, this message translates to:
  /// **'Has your report been resolved?'**
  String get reviewQuestion;

  /// No description provided for @reviewResolvedOption.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get reviewResolvedOption;

  /// No description provided for @reviewUnresolvedOption.
  ///
  /// In en, this message translates to:
  /// **'Not resolved'**
  String get reviewUnresolvedOption;

  /// No description provided for @rateStaffTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate handling staff'**
  String get rateStaffTitle;

  /// No description provided for @rateStaffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please rate the staff member (1 - 5 stars)'**
  String get rateStaffSubtitle;

  /// No description provided for @unresolvedReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason for unresolved'**
  String get unresolvedReasonLabel;

  /// No description provided for @unresolvedReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Please describe why you feel this report is not resolved...'**
  String get unresolvedReasonHint;

  /// No description provided for @attachEvidencePhotos.
  ///
  /// In en, this message translates to:
  /// **'Evidence photos (at least 1 photo required)'**
  String get attachEvidencePhotos;

  /// No description provided for @attachEvidencePhotoHint.
  ///
  /// In en, this message translates to:
  /// **'At least 1 photo and description required to submit'**
  String get attachEvidencePhotoHint;

  /// No description provided for @submitReview.
  ///
  /// In en, this message translates to:
  /// **'Submit review'**
  String get submitReview;

  /// No description provided for @submittingReview.
  ///
  /// In en, this message translates to:
  /// **'Submitting review...'**
  String get submittingReview;

  /// No description provided for @reviewSuccess.
  ///
  /// In en, this message translates to:
  /// **'Review submitted successfully!'**
  String get reviewSuccess;

  /// No description provided for @unresolvedReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Unresolved feedback'**
  String get unresolvedReviewTitle;

  /// No description provided for @resolutionInfo.
  ///
  /// In en, this message translates to:
  /// **'Resolution result'**
  String get resolutionInfo;

  /// No description provided for @resolutionNote.
  ///
  /// In en, this message translates to:
  /// **'Resolution note'**
  String get resolutionNote;

  /// No description provided for @resolutionImages.
  ///
  /// In en, this message translates to:
  /// **'Resolution photos'**
  String get resolutionImages;

  /// No description provided for @resolvedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Completed at'**
  String get resolvedAtLabel;

  /// No description provided for @reviewRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Citizen rating'**
  String get reviewRatingLabel;

  /// No description provided for @cameraOption.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get cameraOption;

  /// No description provided for @galleryOption.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get galleryOption;

  /// No description provided for @closeButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeButton;

  /// No description provided for @rehandling.
  ///
  /// In en, this message translates to:
  /// **'Re-handling'**
  String get rehandling;

  /// No description provided for @unsatisfactoryBadge.
  ///
  /// In en, this message translates to:
  /// **'Unsatisfactory resolution'**
  String get unsatisfactoryBadge;

  /// No description provided for @latestNews.
  ///
  /// In en, this message translates to:
  /// **'Latest News'**
  String get latestNews;

  /// No description provided for @routeNewsList.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get routeNewsList;

  /// No description provided for @emptyNewsTitle.
  ///
  /// In en, this message translates to:
  /// **'No news yet'**
  String get emptyNewsTitle;

  /// No description provided for @emptyNewsDescription.
  ///
  /// In en, this message translates to:
  /// **'There are currently no news or announcements.'**
  String get emptyNewsDescription;

  /// No description provided for @mapNormalReports.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get mapNormalReports;

  /// No description provided for @mapClusterReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report in this area} other{{count} reports in this area}}'**
  String mapClusterReportsTitle(int count);

  /// No description provided for @mapClusterSortHint.
  ///
  /// In en, this message translates to:
  /// **'Most dangerous first, then newest'**
  String get mapClusterSortHint;

  /// No description provided for @mapZoomInForMore.
  ///
  /// In en, this message translates to:
  /// **'Zoom in to see more reports'**
  String get mapZoomInForMore;

  /// No description provided for @mapLoadReportsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load reports on the map'**
  String get mapLoadReportsFailed;

  /// No description provided for @mapFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mapFilterAll;

  /// No description provided for @viewOnMap.
  ///
  /// In en, this message translates to:
  /// **'View on map'**
  String get viewOnMap;

  /// No description provided for @mapFocusedReportHidden.
  ///
  /// In en, this message translates to:
  /// **'This report isn\'t currently shown on the map'**
  String get mapFocusedReportHidden;

  /// No description provided for @locationSection.
  ///
  /// In en, this message translates to:
  /// **'Incident Location'**
  String get locationSection;

  /// No description provided for @noAddress.
  ///
  /// In en, this message translates to:
  /// **'No address provided'**
  String get noAddress;

  /// No description provided for @locationDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Location description'**
  String get locationDescriptionLabel;

  /// No description provided for @nearbyReportsAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report near you} other{{count} reports near you}}'**
  String nearbyReportsAlertTitle(int count);

  /// No description provided for @nearbyDistanceInMeters.
  ///
  /// In en, this message translates to:
  /// **'{distance}m away'**
  String nearbyDistanceInMeters(int distance);

  /// No description provided for @actionUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get actionUnderstood;

  /// No description provided for @actionViewDetail.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get actionViewDetail;

  /// No description provided for @noImages.
  ///
  /// In en, this message translates to:
  /// **'No images available'**
  String get noImages;

  /// No description provided for @actionPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get actionPrevious;

  /// No description provided for @actionNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get actionNext;

  /// No description provided for @editReport.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editReport;

  /// No description provided for @cancelReport.
  ///
  /// In en, this message translates to:
  /// **'Cancel Request'**
  String get cancelReport;

  /// No description provided for @cancelReportConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel Report Request'**
  String get cancelReportConfirmTitle;

  /// No description provided for @cancelReportConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel this report request? It will be moved to the rejected list.'**
  String get cancelReportConfirmMessage;

  /// No description provided for @cancelReportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Report request cancelled successfully'**
  String get cancelReportSuccess;

  /// No description provided for @updateReportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Report updated successfully'**
  String get updateReportSuccess;

  /// No description provided for @youCreatedThisReport.
  ///
  /// In en, this message translates to:
  /// **'You created this report'**
  String get youCreatedThisReport;

  /// No description provided for @myReportBadge.
  ///
  /// In en, this message translates to:
  /// **'Your report'**
  String get myReportBadge;

  /// No description provided for @editReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Report'**
  String get editReportTitle;

  /// No description provided for @editReportOnlyPending.
  ///
  /// In en, this message translates to:
  /// **'Only pending reports can be edited'**
  String get editReportOnlyPending;

  /// No description provided for @cancelReportOnlyPending.
  ///
  /// In en, this message translates to:
  /// **'Only pending reports can be cancelled'**
  String get cancelReportOnlyPending;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'An error occurred, please try again later'**
  String get genericError;

  /// No description provided for @mapSettings.
  ///
  /// In en, this message translates to:
  /// **'Map Settings'**
  String get mapSettings;

  /// No description provided for @mapDensityToggle.
  ///
  /// In en, this message translates to:
  /// **'Show report density'**
  String get mapDensityToggle;

  /// No description provided for @mapDensityDescription.
  ///
  /// In en, this message translates to:
  /// **'Display high-density report areas grouped by color (50m)'**
  String get mapDensityDescription;

  /// No description provided for @densityLegendTitle.
  ///
  /// In en, this message translates to:
  /// **'Report Density'**
  String get densityLegendTitle;

  /// No description provided for @densityLow.
  ///
  /// In en, this message translates to:
  /// **'1–2 reports (Low)'**
  String get densityLow;

  /// No description provided for @densityMedium.
  ///
  /// In en, this message translates to:
  /// **'3–5 reports (Medium)'**
  String get densityMedium;

  /// No description provided for @densityHigh.
  ///
  /// In en, this message translates to:
  /// **'Over 5 reports (High)'**
  String get densityHigh;

  /// No description provided for @mapBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get mapBack;

  /// No description provided for @filterTimeframe.
  ///
  /// In en, this message translates to:
  /// **'Timeframe'**
  String get filterTimeframe;

  /// No description provided for @timeframeAll.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get timeframeAll;

  /// No description provided for @timeframe1Month.
  ///
  /// In en, this message translates to:
  /// **'1 month'**
  String get timeframe1Month;

  /// No description provided for @timeframe3Months.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get timeframe3Months;

  /// No description provided for @timeframe6Months.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get timeframe6Months;

  /// No description provided for @timeframe9Months.
  ///
  /// In en, this message translates to:
  /// **'9 months'**
  String get timeframe9Months;

  /// No description provided for @timeframe12Months.
  ///
  /// In en, this message translates to:
  /// **'12 months'**
  String get timeframe12Months;

  /// No description provided for @routeConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get routeConversations;

  /// No description provided for @routeChatDetail.
  ///
  /// In en, this message translates to:
  /// **'Chat Detail'**
  String get routeChatDetail;

  /// No description provided for @conversations.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get conversations;

  /// No description provided for @noConversations.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet'**
  String get noConversations;

  /// No description provided for @noConversationsSub.
  ///
  /// In en, this message translates to:
  /// **'You can message support staff from the detail of your active reports.'**
  String get noConversationsSub;

  /// No description provided for @searchConversationsPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search by name or content...'**
  String get searchConversationsPlaceholder;

  /// No description provided for @roleStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get roleStaff;

  /// No description provided for @roleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get roleAdmin;

  /// No description provided for @chatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message...'**
  String get chatInputHint;

  /// No description provided for @emptyMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Start chatting!'**
  String get emptyMessages;

  /// No description provided for @errorLoadMessages.
  ///
  /// In en, this message translates to:
  /// **'Failed to load messages'**
  String get errorLoadMessages;

  /// No description provided for @anonymousPerson.
  ///
  /// In en, this message translates to:
  /// **'Anonymous User'**
  String get anonymousPerson;

  /// No description provided for @supportStaff.
  ///
  /// In en, this message translates to:
  /// **'Support Staff'**
  String get supportStaff;

  /// No description provided for @managementBoard.
  ///
  /// In en, this message translates to:
  /// **'Management'**
  String get managementBoard;

  /// No description provided for @chatDisabledNotice.
  ///
  /// In en, this message translates to:
  /// **'The report has been resolved. Chat is currently in read-only history mode.'**
  String get chatDisabledNotice;

  /// No description provided for @chatWithStaff.
  ///
  /// In en, this message translates to:
  /// **'Message staff'**
  String get chatWithStaff;

  /// No description provided for @viewStaffChat.
  ///
  /// In en, this message translates to:
  /// **'View support messages'**
  String get viewStaffChat;

  /// No description provided for @cannotStartChat.
  ///
  /// In en, this message translates to:
  /// **'Unable to start conversation, please try again later'**
  String get cannotStartChat;

  /// No description provided for @routeConversationInfo.
  ///
  /// In en, this message translates to:
  /// **'Conversation Info'**
  String get routeConversationInfo;

  /// No description provided for @conversationInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversation Info'**
  String get conversationInfoTitle;

  /// No description provided for @activeReportsSection.
  ///
  /// In en, this message translates to:
  /// **'Active Reports'**
  String get activeReportsSection;

  /// No description provided for @allReportsProcessed.
  ///
  /// In en, this message translates to:
  /// **'All reports have been processed'**
  String get allReportsProcessed;

  /// No description provided for @conversationClosedNotice.
  ///
  /// In en, this message translates to:
  /// **'Conversation closed as all reports have been processed'**
  String get conversationClosedNotice;

  /// No description provided for @conversationActiveNotice.
  ///
  /// In en, this message translates to:
  /// **'Conversation is currently active'**
  String get conversationActiveNotice;

  /// No description provided for @callButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callButtonLabel;

  /// No description provided for @videoCallButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Video call'**
  String get videoCallButtonLabel;

  /// No description provided for @videoCallComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Video call feature is under development'**
  String get videoCallComingSoon;

  /// No description provided for @conversationRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Conversation info and messages refreshed successfully'**
  String get conversationRefreshed;

  /// No description provided for @conversationRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh conversation, please try again later'**
  String get conversationRefreshFailed;

  /// No description provided for @cannotMakePhoneCall.
  ///
  /// In en, this message translates to:
  /// **'Cannot make phone call'**
  String get cannotMakePhoneCall;

  /// No description provided for @noPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'No phone number available'**
  String get noPhoneNumber;

  /// No description provided for @staffNoPosition.
  ///
  /// In en, this message translates to:
  /// **'No position'**
  String get staffNoPosition;

  /// No description provided for @rehandlingBadge.
  ///
  /// In en, this message translates to:
  /// **'Re-handling'**
  String get rehandlingBadge;

  /// No description provided for @roleClient.
  ///
  /// In en, this message translates to:
  /// **'Resident'**
  String get roleClient;

  /// No description provided for @contextIdentified.
  ///
  /// In en, this message translates to:
  /// **'Identified'**
  String get contextIdentified;

  /// No description provided for @contextAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get contextAnonymous;

  /// No description provided for @contextIdentifiedTag.
  ///
  /// In en, this message translates to:
  /// **'Identified'**
  String get contextIdentifiedTag;

  /// No description provided for @contextAnonymousTag.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get contextAnonymousTag;

  /// No description provided for @noIdentifiedReports.
  ///
  /// In en, this message translates to:
  /// **'No active identified reports'**
  String get noIdentifiedReports;

  /// No description provided for @noAnonymousReports.
  ///
  /// In en, this message translates to:
  /// **'No active anonymous reports'**
  String get noAnonymousReports;

  /// No description provided for @anonymousProtectionBanner.
  ///
  /// In en, this message translates to:
  /// **'Anonymous discussion. Your personal identity is strictly protected.'**
  String get anonymousProtectionBanner;

  /// No description provided for @contextIdentifiedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Identified reports conversation'**
  String get contextIdentifiedTooltip;

  /// No description provided for @contextAnonymousTooltip.
  ///
  /// In en, this message translates to:
  /// **'Anonymous reports conversation'**
  String get contextAnonymousTooltip;

  /// No description provided for @youCreatedThisReportAnonymously.
  ///
  /// In en, this message translates to:
  /// **'You created this report anonymously'**
  String get youCreatedThisReportAnonymously;

  /// No description provided for @callOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Call options'**
  String get callOptionsTitle;

  /// No description provided for @cellularCall.
  ///
  /// In en, this message translates to:
  /// **'Cellular call'**
  String get cellularCall;

  /// No description provided for @cellularCallDesc.
  ///
  /// In en, this message translates to:
  /// **'Open default phone app'**
  String get cellularCallDesc;

  /// No description provided for @freeCall.
  ///
  /// In en, this message translates to:
  /// **'Free in-app voice call'**
  String get freeCall;

  /// No description provided for @featureUnderDevelopment.
  ///
  /// In en, this message translates to:
  /// **'Feature under development'**
  String get featureUnderDevelopment;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @phoneNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Phone number is not available'**
  String get phoneNotAvailable;

  /// No description provided for @freeCallComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Free in-app voice call feature is under development'**
  String get freeCallComingSoon;

  /// No description provided for @searchReportsPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search by title, description or address...'**
  String get searchReportsPlaceholder;

  /// No description provided for @noMatchingReports.
  ///
  /// In en, this message translates to:
  /// **'No matching reports'**
  String get noMatchingReports;

  /// No description provided for @sortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortLabel;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @resultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String resultsCount(int count);

  /// No description provided for @nearbyLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location. Showing the latest reports instead.'**
  String get nearbyLocationUnavailable;

  /// No description provided for @filterSelectedTooltip.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String filterSelectedTooltip(Object label, Object value);

  /// No description provided for @pickSingleDate.
  ///
  /// In en, this message translates to:
  /// **'A specific day…'**
  String get pickSingleDate;

  /// No description provided for @pickDateRange.
  ///
  /// In en, this message translates to:
  /// **'A date range…'**
  String get pickDateRange;

  /// No description provided for @notificationFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationFilterUnread;

  /// No description provided for @notificationFilterUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'Unread ({count})'**
  String notificationFilterUnreadCount(String count);

  /// No description provided for @allNotificationsRead.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up'**
  String get allNotificationsRead;

  /// No description provided for @viewAllNotifications.
  ///
  /// In en, this message translates to:
  /// **'View all notifications'**
  String get viewAllNotifications;

  /// No description provided for @contextIdentifiedExplanation.
  ///
  /// In en, this message translates to:
  /// **'Identified: Staff will know that you created this report.'**
  String get contextIdentifiedExplanation;

  /// No description provided for @contextAnonymousExplanation.
  ///
  /// In en, this message translates to:
  /// **'Anonymous: Staff will definitely not know who created this report.'**
  String get contextAnonymousExplanation;

  /// No description provided for @contextExplanationTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversation Context Info'**
  String get contextExplanationTitle;

  /// No description provided for @contextExplanationGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get contextExplanationGotIt;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose photo from gallery'**
  String get chooseFromGallery;

  /// No description provided for @chooseVideo.
  ///
  /// In en, this message translates to:
  /// **'Choose video'**
  String get chooseVideo;

  /// No description provided for @attachReport.
  ///
  /// In en, this message translates to:
  /// **'Attach report'**
  String get attachReport;

  /// No description provided for @markAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get markAsRead;

  /// No description provided for @typingText.
  ///
  /// In en, this message translates to:
  /// **'typing...'**
  String get typingText;

  /// No description provided for @pressAndHoldToRecord.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to record'**
  String get pressAndHoldToRecord;

  /// No description provided for @slideLeftToCancel.
  ///
  /// In en, this message translates to:
  /// **'Slide left to cancel'**
  String get slideLeftToCancel;

  /// No description provided for @releaseToCancel.
  ///
  /// In en, this message translates to:
  /// **'Release to cancel'**
  String get releaseToCancel;

  /// No description provided for @selectReportToAttach.
  ///
  /// In en, this message translates to:
  /// **'Select report to attach'**
  String get selectReportToAttach;

  /// No description provided for @voiceMessageSnippet.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get voiceMessageSnippet;

  /// No description provided for @imageSnippet.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get imageSnippet;

  /// No description provided for @videoSnippet.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoSnippet;

  /// No description provided for @attachedReportSnippet.
  ///
  /// In en, this message translates to:
  /// **'Attached report'**
  String get attachedReportSnippet;

  /// No description provided for @reportDeadlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Resolution deadline'**
  String get reportDeadlineLabel;

  /// No description provided for @deadlineOverdueBadge.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get deadlineOverdueBadge;

  /// No description provided for @daysRemainingLabel.
  ///
  /// In en, this message translates to:
  /// **'{days} days left'**
  String daysRemainingLabel(int days);

  /// No description provided for @overdueOnlyFilter.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdueOnlyFilter;

  /// No description provided for @rejectedReasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Rejection Reason'**
  String get rejectedReasonTitle;

  /// No description provided for @noRejectionReasonProvided.
  ///
  /// In en, this message translates to:
  /// **'Rejected by administrator.'**
  String get noRejectionReasonProvided;

  /// No description provided for @reportCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Incident Category'**
  String get reportCategoryLabel;

  /// No description provided for @reportCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'Select a category'**
  String get reportCategoryHint;

  /// No description provided for @reportCategoryRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select an incident category'**
  String get reportCategoryRequired;

  /// No description provided for @reportCategoryLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load categories'**
  String get reportCategoryLoadError;

  /// No description provided for @reportCategoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No categories available'**
  String get reportCategoryEmpty;

  /// No description provided for @callFreeVoiceDesc.
  ///
  /// In en, this message translates to:
  /// **'Free internet voice call'**
  String get callFreeVoiceDesc;

  /// No description provided for @callPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Voice call unavailable for this conversation'**
  String get callPermissionDenied;

  /// No description provided for @callActionLabel.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callActionLabel;

  /// No description provided for @emergencyContacts.
  ///
  /// In en, this message translates to:
  /// **'Emergency contacts'**
  String get emergencyContacts;

  /// No description provided for @emergencyTabMine.
  ///
  /// In en, this message translates to:
  /// **'My contacts'**
  String get emergencyTabMine;

  /// No description provided for @emergencyTabGuardian.
  ///
  /// In en, this message translates to:
  /// **'I look out for'**
  String get emergencyTabGuardian;

  /// No description provided for @emergencyAddContact.
  ///
  /// In en, this message translates to:
  /// **'Add contact'**
  String get emergencyAddContact;

  /// No description provided for @emergencyCapacity.
  ///
  /// In en, this message translates to:
  /// **'{count}/{max} · Receive your SOS'**
  String emergencyCapacity(Object count, Object max);

  /// No description provided for @emergencyLimitShort.
  ///
  /// In en, this message translates to:
  /// **'All 5 contacts added'**
  String get emergencyLimitShort;

  /// No description provided for @emergencyEmptyMineTitle.
  ///
  /// In en, this message translates to:
  /// **'No emergency contacts yet'**
  String get emergencyEmptyMineTitle;

  /// No description provided for @emergencyReorder.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get emergencyReorder;

  /// No description provided for @emergencyReorderDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get emergencyReorderDone;

  /// No description provided for @emergencyInviteFrom.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to add you'**
  String emergencyInviteFrom(Object name);

  /// No description provided for @emergencyEmptyMine.
  ///
  /// In en, this message translates to:
  /// **'No one is on your emergency list yet. Add family or friends so they are alerted if something happens to you.'**
  String get emergencyEmptyMine;

  /// No description provided for @emergencyStatusAwaitingInvite.
  ///
  /// In en, this message translates to:
  /// **'Awaiting reply'**
  String get emergencyStatusAwaitingInvite;

  /// No description provided for @emergencyStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get emergencyStatusRejected;

  /// No description provided for @emergencyStatusRevoked.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get emergencyStatusRevoked;

  /// No description provided for @emergencyChannelApp.
  ///
  /// In en, this message translates to:
  /// **'Alerts in the app'**
  String get emergencyChannelApp;

  /// No description provided for @emergencyChannelSms.
  ///
  /// In en, this message translates to:
  /// **'Alerts by SMS'**
  String get emergencyChannelSms;

  /// No description provided for @emergencyRelationParent.
  ///
  /// In en, this message translates to:
  /// **'Parent'**
  String get emergencyRelationParent;

  /// No description provided for @emergencyRelationSpouse.
  ///
  /// In en, this message translates to:
  /// **'Spouse'**
  String get emergencyRelationSpouse;

  /// No description provided for @emergencyRelationChild.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get emergencyRelationChild;

  /// No description provided for @emergencyRelationSibling.
  ///
  /// In en, this message translates to:
  /// **'Sibling'**
  String get emergencyRelationSibling;

  /// No description provided for @emergencyRelationRelative.
  ///
  /// In en, this message translates to:
  /// **'Relative'**
  String get emergencyRelationRelative;

  /// No description provided for @emergencyRelationFriend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get emergencyRelationFriend;

  /// No description provided for @emergencyRelationNeighbor.
  ///
  /// In en, this message translates to:
  /// **'Neighbour'**
  String get emergencyRelationNeighbor;

  /// No description provided for @emergencyRelationOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get emergencyRelationOther;

  /// No description provided for @emergencyEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get emergencyEdit;

  /// No description provided for @emergencyDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get emergencyDelete;

  /// No description provided for @emergencyMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get emergencyMoreActions;

  /// No description provided for @emergencyDragHandle.
  ///
  /// In en, this message translates to:
  /// **'Drag to change priority'**
  String get emergencyDragHandle;

  /// No description provided for @emergencyDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from your emergency list?'**
  String emergencyDeleteTitle(Object name);

  /// No description provided for @emergencyDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer receive your SOS alerts.'**
  String emergencyDeleteMessage(Object name);

  /// No description provided for @emergencyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Contact removed'**
  String get emergencyDeleted;

  /// No description provided for @emergencyFormAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add emergency contact'**
  String get emergencyFormAddTitle;

  /// No description provided for @emergencyFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit emergency contact'**
  String get emergencyFormEditTitle;

  /// No description provided for @emergencyFormName.
  ///
  /// In en, this message translates to:
  /// **'Contact name'**
  String get emergencyFormName;

  /// No description provided for @emergencyFormNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name'**
  String get emergencyFormNameRequired;

  /// No description provided for @emergencyFormPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a phone number'**
  String get emergencyFormPhoneRequired;

  /// No description provided for @emergencyFormPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid Vietnamese mobile number'**
  String get emergencyFormPhoneInvalid;

  /// No description provided for @emergencyFormRelationship.
  ///
  /// In en, this message translates to:
  /// **'Relationship'**
  String get emergencyFormRelationship;

  /// No description provided for @emergencyFormRelationshipRequired.
  ///
  /// In en, this message translates to:
  /// **'Please choose a relationship'**
  String get emergencyFormRelationshipRequired;

  /// No description provided for @emergencyFormAccountEmail.
  ///
  /// In en, this message translates to:
  /// **'SmartSpace account email (optional)'**
  String get emergencyFormAccountEmail;

  /// No description provided for @emergencyFormAccountEmailHelp.
  ///
  /// In en, this message translates to:
  /// **'If this person uses SmartSpace, they get the invitation and alerts in the app. Leave it empty to reach them by SMS.'**
  String get emergencyFormAccountEmailHelp;

  /// No description provided for @emergencyFormEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get emergencyFormEmailInvalid;

  /// No description provided for @emergencyFormConsent.
  ///
  /// In en, this message translates to:
  /// **'I confirm this person agreed to receive my emergency alerts by SMS'**
  String get emergencyFormConsent;

  /// No description provided for @emergencyFormConsentRequired.
  ///
  /// In en, this message translates to:
  /// **'Please confirm this person agreed'**
  String get emergencyFormConsentRequired;

  /// No description provided for @emergencyFormReconfirmNote.
  ///
  /// In en, this message translates to:
  /// **'Changing the phone number or linked account asks this person to agree again.'**
  String get emergencyFormReconfirmNote;

  /// No description provided for @emergencyFormSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get emergencyFormSave;

  /// No description provided for @emergencyInviteSent.
  ///
  /// In en, this message translates to:
  /// **'Invitation sent to {name} in the app'**
  String emergencyInviteSent(Object name);

  /// No description provided for @emergencyContactSaved.
  ///
  /// In en, this message translates to:
  /// **'Contact saved'**
  String get emergencyContactSaved;

  /// No description provided for @emergencyGuardianIntro.
  ///
  /// In en, this message translates to:
  /// **'People who added you to their emergency list. You are alerted when they send an SOS.'**
  String get emergencyGuardianIntro;

  /// No description provided for @emergencyInvitationsHeader.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get emergencyInvitationsHeader;

  /// No description provided for @emergencyGuardingHeader.
  ///
  /// In en, this message translates to:
  /// **'Looking out for'**
  String get emergencyGuardingHeader;

  /// No description provided for @emergencyListedAs.
  ///
  /// In en, this message translates to:
  /// **'Listed as: {relationship}'**
  String emergencyListedAs(Object relationship);

  /// No description provided for @emergencyAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get emergencyAccept;

  /// No description provided for @emergencyDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get emergencyDecline;

  /// No description provided for @emergencyLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave list'**
  String get emergencyLeave;

  /// No description provided for @emergencyLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave {name}\'s emergency list?'**
  String emergencyLeaveTitle(Object name);

  /// No description provided for @emergencyLeaveMessage.
  ///
  /// In en, this message translates to:
  /// **'You will stop receiving SOS alerts from {name}. They will be told.'**
  String emergencyLeaveMessage(Object name);

  /// No description provided for @emergencyAccepted.
  ///
  /// In en, this message translates to:
  /// **'You are now {name}\'s emergency contact'**
  String emergencyAccepted(Object name);

  /// No description provided for @emergencyDeclined.
  ///
  /// In en, this message translates to:
  /// **'Invitation declined'**
  String get emergencyDeclined;

  /// No description provided for @emergencyLeft.
  ///
  /// In en, this message translates to:
  /// **'You left the emergency list'**
  String get emergencyLeft;

  /// No description provided for @emergencyEmptyGuardian.
  ///
  /// In en, this message translates to:
  /// **'No one has added you to their emergency list.'**
  String get emergencyEmptyGuardian;

  /// No description provided for @emergencyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your emergency contacts.'**
  String get emergencyLoadFailed;

  /// No description provided for @sosSlideLabel.
  ///
  /// In en, this message translates to:
  /// **'Slide to send SOS'**
  String get sosSlideLabel;

  /// No description provided for @sosSlideSemantics.
  ///
  /// In en, this message translates to:
  /// **'Send SOS'**
  String get sosSlideSemantics;

  /// No description provided for @sosSlideHint.
  ///
  /// In en, this message translates to:
  /// **'The management board and your emergency contacts get your location'**
  String get sosSlideHint;

  /// No description provided for @sosConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Send an SOS?'**
  String get sosConfirmTitle;

  /// No description provided for @sosConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The management board and your emergency contacts will get your location right away.'**
  String get sosConfirmMessage;

  /// No description provided for @sosConfirmSend.
  ///
  /// In en, this message translates to:
  /// **'Send SOS'**
  String get sosConfirmSend;

  /// No description provided for @sosActiveBanner.
  ///
  /// In en, this message translates to:
  /// **'Your SOS is active'**
  String get sosActiveBanner;

  /// No description provided for @sosActiveBannerHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to see status or end it'**
  String get sosActiveBannerHint;

  /// No description provided for @sosCountdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Sending SOS'**
  String get sosCountdownTitle;

  /// No description provided for @sosCountdownMessage.
  ///
  /// In en, this message translates to:
  /// **'Your SOS goes out in {seconds} s'**
  String sosCountdownMessage(Object seconds);

  /// No description provided for @sosLocating.
  ///
  /// In en, this message translates to:
  /// **'Getting your location…'**
  String get sosLocating;

  /// No description provided for @sosSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get sosSending;

  /// No description provided for @sosLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not get your location. Turn on location and try again, or call an emergency number now.'**
  String get sosLocationUnavailable;

  /// No description provided for @sosLocationPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'SmartSpace needs location access to send an SOS.'**
  String get sosLocationPermissionDenied;

  /// No description provided for @sosOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get sosOpenSettings;

  /// No description provided for @sosSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the SOS. Try again or call an emergency number now.'**
  String get sosSendFailed;

  /// No description provided for @sosActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS active'**
  String get sosActiveTitle;

  /// No description provided for @sosWaitingAck.
  ///
  /// In en, this message translates to:
  /// **'The management board and {count} contacts were alerted. Waiting for a response.'**
  String sosWaitingAck(Object count);

  /// No description provided for @sosAcknowledgedBy.
  ///
  /// In en, this message translates to:
  /// **'{name} received your SOS and is helping you.'**
  String sosAcknowledgedBy(Object name);

  /// No description provided for @sosLocationUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Location updated at {time}'**
  String sosLocationUpdatedAt(Object time);

  /// No description provided for @sosSharingLocation.
  ///
  /// In en, this message translates to:
  /// **'Sharing your location every 15 seconds'**
  String get sosSharingLocation;

  /// No description provided for @sosCallEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency numbers'**
  String get sosCallEmergency;

  /// No description provided for @sosCallPolice.
  ///
  /// In en, this message translates to:
  /// **'Police 113'**
  String get sosCallPolice;

  /// No description provided for @sosCallFire.
  ///
  /// In en, this message translates to:
  /// **'Fire 114'**
  String get sosCallFire;

  /// No description provided for @sosCallAmbulance.
  ///
  /// In en, this message translates to:
  /// **'Ambulance 115'**
  String get sosCallAmbulance;

  /// No description provided for @sosCallRescue.
  ///
  /// In en, this message translates to:
  /// **'Rescue 112'**
  String get sosCallRescue;

  /// No description provided for @sosImSafe.
  ///
  /// In en, this message translates to:
  /// **'I am safe'**
  String get sosImSafe;

  /// No description provided for @sosSafeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'End your SOS?'**
  String get sosSafeConfirmTitle;

  /// No description provided for @sosSafeConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The management board and your emergency contacts will be told you are safe.'**
  String get sosSafeConfirmMessage;

  /// No description provided for @sosEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS ended'**
  String get sosEndedTitle;

  /// No description provided for @sosEndedSafe.
  ///
  /// In en, this message translates to:
  /// **'Glad you are safe. Everyone has been told.'**
  String get sosEndedSafe;

  /// No description provided for @sosEndedByAdmin.
  ///
  /// In en, this message translates to:
  /// **'The management board closed your SOS.'**
  String get sosEndedByAdmin;

  /// No description provided for @sosBackHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get sosBackHome;

  /// No description provided for @sosTrackingNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS active'**
  String get sosTrackingNotifTitle;

  /// No description provided for @sosTrackingNotifText.
  ///
  /// In en, this message translates to:
  /// **'Sharing your location with the management board and your emergency contacts'**
  String get sosTrackingNotifText;

  /// No description provided for @sosWatchTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS from {name}'**
  String sosWatchTitle(Object name);

  /// No description provided for @sosWatchActive.
  ///
  /// In en, this message translates to:
  /// **'{name} needs urgent help'**
  String sosWatchActive(Object name);

  /// No description provided for @sosWatchAcknowledged.
  ///
  /// In en, this message translates to:
  /// **'The management board is handling it'**
  String get sosWatchAcknowledged;

  /// No description provided for @sosWatchSafe.
  ///
  /// In en, this message translates to:
  /// **'{name} is safe'**
  String sosWatchSafe(Object name);

  /// No description provided for @sosWatchClosed.
  ///
  /// In en, this message translates to:
  /// **'This SOS has ended'**
  String get sosWatchClosed;

  /// No description provided for @sosOpenMap.
  ///
  /// In en, this message translates to:
  /// **'Open map'**
  String get sosOpenMap;

  /// No description provided for @sosCallPerson.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String sosCallPerson(Object name);

  /// No description provided for @sosLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this SOS.'**
  String get sosLoadFailed;

  /// No description provided for @sosSentAt.
  ///
  /// In en, this message translates to:
  /// **'Sent at {time}'**
  String sosSentAt(Object time);

  /// No description provided for @sosAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accurate to about {meters} m'**
  String sosAccuracy(Object meters);

  /// No description provided for @sosSendNow.
  ///
  /// In en, this message translates to:
  /// **'Send SOS immediately'**
  String get sosSendNow;

  /// No description provided for @sosCancelCountdown.
  ///
  /// In en, this message translates to:
  /// **'Cancel SOS'**
  String get sosCancelCountdown;

  /// No description provided for @sosCountdownCancelHint.
  ///
  /// In en, this message translates to:
  /// **'Tap Cancel SOS if triggered by mistake. Emergency dispatch starts automatically when the timer reaches 0.'**
  String get sosCountdownCancelHint;

  /// No description provided for @sosLocationRequiredToSend.
  ///
  /// In en, this message translates to:
  /// **'Please turn on device location to send an SOS signal.'**
  String get sosLocationRequiredToSend;

  /// No description provided for @sosTurnOnLocation.
  ///
  /// In en, this message translates to:
  /// **'Turn on location'**
  String get sosTurnOnLocation;

  /// No description provided for @sosStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for response'**
  String get sosStatusWaiting;

  /// No description provided for @sosStatusHandling.
  ///
  /// In en, this message translates to:
  /// **'Being handled'**
  String get sosStatusHandling;

  /// No description provided for @sosStatusResolved.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get sosStatusResolved;

  /// No description provided for @sosAssignedAdminLabel.
  ///
  /// In en, this message translates to:
  /// **'Assigned administrator'**
  String get sosAssignedAdminLabel;

  /// No description provided for @sosWaitingForAdminShort.
  ///
  /// In en, this message translates to:
  /// **'Alert sent — waiting for an administrator to accept'**
  String get sosWaitingForAdminShort;

  /// No description provided for @sosCompletedByAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS completed'**
  String get sosCompletedByAdminTitle;

  /// No description provided for @sosCompletedByAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{name} has completed and closed your SOS signal.'**
  String sosCompletedByAdminSubtitle(Object name);

  /// No description provided for @sosAdminNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Administrator notes'**
  String get sosAdminNoteLabel;

  /// No description provided for @sosAdminNoNote.
  ///
  /// In en, this message translates to:
  /// **'No additional notes from the administrator.'**
  String get sosAdminNoNote;

  /// No description provided for @sosCloseAndReturnHome.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get sosCloseAndReturnHome;

  /// No description provided for @sosCloseReasonTitle.
  ///
  /// In en, this message translates to:
  /// **'End SOS signal'**
  String get sosCloseReasonTitle;

  /// No description provided for @sosCloseReasonSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please let us know why you are closing this SOS.'**
  String get sosCloseReasonSubtitle;

  /// No description provided for @sosCloseReasonSafe.
  ///
  /// In en, this message translates to:
  /// **'I am safe now'**
  String get sosCloseReasonSafe;

  /// No description provided for @sosCloseReasonFalseAlarm.
  ///
  /// In en, this message translates to:
  /// **'Accidental / False alarm'**
  String get sosCloseReasonFalseAlarm;

  /// No description provided for @sosCloseReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other reason'**
  String get sosCloseReasonOther;

  /// No description provided for @sosCloseReasonNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get sosCloseReasonNoteLabel;

  /// No description provided for @sosCloseReasonOtherHint.
  ///
  /// In en, this message translates to:
  /// **'Describe your reason...'**
  String get sosCloseReasonOtherHint;

  /// No description provided for @sosCloseReasonOtherRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a reason before ending the SOS.'**
  String get sosCloseReasonOtherRequired;

  /// No description provided for @sosConfirmEndAction.
  ///
  /// In en, this message translates to:
  /// **'End SOS'**
  String get sosConfirmEndAction;

  /// No description provided for @sosClosedSuccessToast.
  ///
  /// In en, this message translates to:
  /// **'Your SOS signal has been closed.'**
  String get sosClosedSuccessToast;

  /// No description provided for @sosHistory.
  ///
  /// In en, this message translates to:
  /// **'SOS History'**
  String get sosHistory;

  /// No description provided for @sosHistoryTabActive.
  ///
  /// In en, this message translates to:
  /// **'Active SOS'**
  String get sosHistoryTabActive;

  /// No description provided for @sosHistoryTabClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed history'**
  String get sosHistoryTabClosed;

  /// No description provided for @sosHistoryEmptyActive.
  ///
  /// In en, this message translates to:
  /// **'No active SOS signals right now.'**
  String get sosHistoryEmptyActive;

  /// No description provided for @sosHistoryEmptyClosed.
  ///
  /// In en, this message translates to:
  /// **'No closed SOS history yet.'**
  String get sosHistoryEmptyClosed;

  /// No description provided for @sosHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load SOS history.'**
  String get sosHistoryLoadFailed;

  /// No description provided for @sosHistoryLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load more SOS history.'**
  String get sosHistoryLoadMoreFailed;

  /// No description provided for @sosHistoryAwaitingAdmin.
  ///
  /// In en, this message translates to:
  /// **'Awaiting administrator'**
  String get sosHistoryAwaitingAdmin;

  /// No description provided for @sosDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS Detail'**
  String get sosDetailTitle;

  /// No description provided for @sosTimelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get sosTimelineTitle;

  /// No description provided for @sosTimelineCreated.
  ///
  /// In en, this message translates to:
  /// **'SOS sent'**
  String get sosTimelineCreated;

  /// No description provided for @sosTimelineAcknowledged.
  ///
  /// In en, this message translates to:
  /// **'Accepted by {name}'**
  String sosTimelineAcknowledged(Object name);

  /// No description provided for @sosTimelineResolvedByAdmin.
  ///
  /// In en, this message translates to:
  /// **'Completed by {name}'**
  String sosTimelineResolvedByAdmin(Object name);

  /// No description provided for @sosTimelineResolvedByClient.
  ///
  /// In en, this message translates to:
  /// **'Ended by you'**
  String get sosTimelineResolvedByClient;

  /// No description provided for @sosClientReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Your termination reason'**
  String get sosClientReasonLabel;

  /// No description provided for @sosVerificationLabel.
  ///
  /// In en, this message translates to:
  /// **'Verification result'**
  String get sosVerificationLabel;

  /// No description provided for @sosVerificationPending.
  ///
  /// In en, this message translates to:
  /// **'Pending administrator verification'**
  String get sosVerificationPending;

  /// No description provided for @sosVerificationReal.
  ///
  /// In en, this message translates to:
  /// **'Verified real SOS'**
  String get sosVerificationReal;

  /// No description provided for @sosVerificationFalse.
  ///
  /// In en, this message translates to:
  /// **'Verified false alarm'**
  String get sosVerificationFalse;

  /// No description provided for @sosTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Location history'**
  String get sosTrackTitle;

  /// No description provided for @sosEndedAt.
  ///
  /// In en, this message translates to:
  /// **'Ended at {time}'**
  String sosEndedAt(Object time);

  /// No description provided for @sosNotifiedContactsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} emergency contacts notified'**
  String sosNotifiedContactsCount(Object count);

  /// No description provided for @mapDensityToolbarLabel.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get mapDensityToolbarLabel;

  /// No description provided for @mapDensityToolbarTooltip.
  ///
  /// In en, this message translates to:
  /// **'Toggle report density layer'**
  String get mapDensityToolbarTooltip;

  /// No description provided for @reportUploadInProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Sending incident report'**
  String get reportUploadInProgressTitle;

  /// No description provided for @reportUploadImagesSummary.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{total} photos uploaded'**
  String reportUploadImagesSummary(int completed, int total);

  /// No description provided for @reportUploadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Report upload failed'**
  String get reportUploadFailedTitle;

  /// No description provided for @reportUploadPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing images...'**
  String get reportUploadPreparing;

  /// No description provided for @incidentMap.
  ///
  /// In en, this message translates to:
  /// **'Incident Map'**
  String get incidentMap;

  /// No description provided for @sidebarSectionReports.
  ///
  /// In en, this message translates to:
  /// **'Incidents & Map'**
  String get sidebarSectionReports;

  /// No description provided for @sidebarSectionInfo.
  ///
  /// In en, this message translates to:
  /// **'News & Support'**
  String get sidebarSectionInfo;

  /// No description provided for @reportAddressHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Tower A - Apt 1205'**
  String get reportAddressHint;

  /// No description provided for @reportAddressPrefilledHelper.
  ///
  /// In en, this message translates to:
  /// **'Auto-filled from your resident profile or saved address'**
  String get reportAddressPrefilledHelper;

  /// No description provided for @reportRecentAddressesLabel.
  ///
  /// In en, this message translates to:
  /// **'Saved & recent addresses'**
  String get reportRecentAddressesLabel;

  /// No description provided for @reportSaveDefaultAddress.
  ///
  /// In en, this message translates to:
  /// **'Save as default apartment address'**
  String get reportSaveDefaultAddress;

  /// No description provided for @clearAddressTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear address'**
  String get clearAddressTooltip;

  /// No description provided for @defaultApartmentAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Default apartment address'**
  String get defaultApartmentAddressLabel;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
