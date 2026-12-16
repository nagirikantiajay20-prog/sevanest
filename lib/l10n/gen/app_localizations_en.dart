// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'SevaNest';

  @override
  String get appTagline => 'Verified Help. Trusted Homes.';

  @override
  String get navHome => 'Home';

  @override
  String get navBookings => 'Bookings';

  @override
  String get navFavourites => 'Favourites';

  @override
  String get navAccount => 'Account';

  @override
  String get retry => 'Retry';

  @override
  String get loading => 'Loading';

  @override
  String get emptyDefaultTitle => 'Nothing here yet';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorTimeout =>
      'We\'re taking a little longer than expected. Please try again.';

  @override
  String get errorConflictGeneric =>
      'This was already updated. Please refresh to see the latest status.';

  @override
  String get errorWorkerUnavailable =>
      'This worker is no longer available. Please choose another worker.';

  @override
  String get errorDuplicateBooking =>
      'You already have this request in progress. Please check your bookings.';

  @override
  String get errorOffline =>
      'You\'re offline. Connect to the internet to do this - nothing was sent.';

  @override
  String get errorNetwork =>
      'Couldn\'t reach SevaNest. Check your connection and try again.';

  @override
  String get errorSessionExpired => 'Please sign in again.';

  @override
  String get errorNotFound =>
      'We couldn\'t find that. It may have been removed. Go back and try again.';

  @override
  String get errorRateLimited =>
      'You\'re trying too fast. Please wait a moment and try again.';

  @override
  String errorRateLimitedIn(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return 'You\'re trying too fast. Please try again in $_temp0.';
  }

  @override
  String get errorForbidden => 'You don\'t have access to this.';

  @override
  String get errorServer =>
      'Our servers are having trouble. Please try again shortly.';

  @override
  String get staleBanner => 'Showing earlier data. Couldn\'t refresh.';

  @override
  String get verified => 'Verified';

  @override
  String get verificationInProgress => 'Verification in progress';

  @override
  String get splashTagline => 'Trusted help for your home';

  @override
  String get splashTaglineHi => 'आपके घर का भरोसेमंद साथी';

  @override
  String get splashLoading => 'Getting things ready...';

  @override
  String get getStarted => 'Get Started';

  @override
  String get workerAppShort => 'Worker App';

  @override
  String get workerAppUnavailable =>
      'The Worker app link is not set up yet. Please try again later.';

  @override
  String get homePhotoLabel => 'Home photo';

  @override
  String get homePhotoRequired => 'Add a photo of your home to continue.';

  @override
  String get homePhotoUpload => 'Upload Home Photo';

  @override
  String get homePhotoHelp => 'Helps the worker find your home.';

  @override
  String get homePhotoGallery => 'Choose from gallery';

  @override
  String get homePhotoCamera => 'Take a photo';

  @override
  String get homePhotoReplace => 'Replace';

  @override
  String get homePhotoRemove => 'Remove';

  @override
  String get homePhotoBadFormat => 'Use a JPG or PNG photo.';

  @override
  String get homePhotoTooBig =>
      'That photo is over 5 MB. Choose a smaller one.';

  @override
  String get homePhotoPermission =>
      'Photo or camera access is off. Allow it in Settings to add a photo.';

  @override
  String get homePhotoUploadFailed =>
      'Address saved, but the home photo could not be uploaded. Edit the address to try again.';

  @override
  String get splashSlow => 'Still loading. Your connection seems slow.';

  @override
  String get splashFailedTitle => 'Can\'t connect right now';

  @override
  String get splashFailedBody => 'Please check your internet and try again.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get signInAgain => 'Sign in again';

  @override
  String get contactSupport => 'Contact support';

  @override
  String get supportUnavailable =>
      'Support contact isn\'t available right now.';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get trustVerifiedWorkers => 'Verified workers';

  @override
  String get trustSecurePayments => 'Secure payments';

  @override
  String get trustHelpSupport => 'Help & support';

  @override
  String get loginHeadline => 'A safer, happier home starts here';

  @override
  String get loginSubhead =>
      'Book nearby professionals for all your home needs.';

  @override
  String get brandCaption => 'TRUSTED HOME SERVICES';

  @override
  String get loginHeading => 'Log in or sign up';

  @override
  String loginHelp(int digits) {
    return 'We\'ll send a $digits-digit code to verify your number.';
  }

  @override
  String get mobileLabel => 'Mobile number';

  @override
  String get mobileHint => '98765 43210';

  @override
  String get mobileInvalid => 'Enter a valid 10-digit mobile number';

  @override
  String get getOtp => 'Get OTP';

  @override
  String get sendingCode => 'Sending code...';

  @override
  String get sendFailedTitle => 'Couldn\'t send the code';

  @override
  String get sendFailedNetwork =>
      'Check your internet connection and tap Get OTP again.';

  @override
  String rateLimitedWait(String time) {
    return 'Too many requests. Please try again in $time.';
  }

  @override
  String get loginTrustNearby => 'Nearby professionals';

  @override
  String get loginTrustSupport => 'Dedicated support';

  @override
  String get legalPrefix => 'By continuing, you agree to our ';

  @override
  String get legalAnd => ' and ';

  @override
  String get termsOfService => 'Terms of service';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get linkUnavailable => 'This link isn\'t available yet.';

  @override
  String get languageButtonLabel => 'Change language';

  @override
  String get chooseLanguage => 'Choose your language';

  @override
  String get chooseLanguageHint => 'You can change this anytime in Settings.';

  @override
  String get otpTitle => 'Verify your number';

  @override
  String otpEnterCode(int digits) {
    return 'Enter the $digits-digit code we sent to';
  }

  @override
  String get changeNumber => 'Change number';

  @override
  String resendIn(String time) {
    return 'Resend code in $time';
  }

  @override
  String get resendCode => 'Resend code';

  @override
  String get otpDidntGet => 'Didn\'t get it? Check your number or try again.';

  @override
  String get verifyContinue => 'Verify & continue';

  @override
  String get verifying => 'Verifying...';

  @override
  String get demoOtpLabel => 'Your code (test mode)';

  @override
  String get demoOtpCopy => 'Copy code';

  @override
  String get demoOtpCopied => 'Code copied';

  @override
  String get verifiedLabel => 'Verified';

  @override
  String get numberVerified => 'Number verified';

  @override
  String get otpWrong => 'That code isn\'t correct. Please try again.';

  @override
  String get otpExpired => 'This code has expired. Request a new one.';

  @override
  String get tooManyAttempts => 'Too many attempts';

  @override
  String tooManyWait(int minutes) {
    return 'Please wait $minutes minutes or contact support.';
  }

  @override
  String otpFooter(int minutes) {
    return 'We never share your number. This code expires in $minutes minutes.';
  }

  @override
  String get otpSentAgain => 'Code sent again';

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get save => 'Save';

  @override
  String get continueLabel => 'Continue';

  @override
  String get saving => 'Saving...';

  @override
  String get requiredField => 'Required';

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get discardBody => 'Your changes will be lost.';

  @override
  String get discard => 'Discard';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get profileSetupTitle => 'Tell us about you';

  @override
  String get profileSetupSubtitle => 'Takes less than a minute.';

  @override
  String get fullNameLabel => 'Full name';

  @override
  String get fullNameHint => 'e.g. Priya Sharma';

  @override
  String get fullNameHelp => 'As you\'d like workers to address you.';

  @override
  String get nameInvalid => 'Enter your name (2–60 letters)';

  @override
  String get emailLabel => 'Email';

  @override
  String get emailHint => 'name@example.com';

  @override
  String get emailHelp => 'For receipts and booking updates.';

  @override
  String get emailRequired => 'Email is required';

  @override
  String get skipForNow => 'Skip for now';

  @override
  String get emailInvalid => 'Enter a valid email like name@example.com';

  @override
  String get preferredLanguage => 'Preferred language';

  @override
  String profileProgress(int percent) {
    return 'Profile $percent% complete';
  }

  @override
  String get profileHintName => 'Add your name to continue';

  @override
  String get profileHintAddress => 'Add your home address';

  @override
  String get profileHintEmail => 'Add an email for receipts';

  @override
  String get profileHintPhoto => 'Add a profile photo';

  @override
  String get profileHintDone => 'All set. Tap Continue';

  @override
  String get profileTitle => 'My profile';

  @override
  String get profileUpdated => 'Profile updated';

  @override
  String get profilePhotoAdd => 'Add a photo';

  @override
  String get profilePhotoChange => 'Change photo';

  @override
  String get profilePhotoUpdated => 'Photo updated';

  @override
  String get profileMobileLocked =>
      'Your number is your login and can\'t be changed here.';

  @override
  String get verificationLabel => 'Verification';

  @override
  String get addressesTitle => 'Saved addresses';

  @override
  String get addAddress => 'Add address';

  @override
  String get editAddressTitle => 'Edit address';

  @override
  String get addFirstAddress => 'Add your first address';

  @override
  String get addFirstAddressHelp => 'We need it to find workers near you.';

  @override
  String get addressLabelLabel => 'Label';

  @override
  String get addressLabelHint => 'e.g. Gym, Friend\'s place';

  @override
  String get houseLabel => 'House / flat no.';

  @override
  String get houseHint => 'House or flat number';

  @override
  String get streetLabel => 'Building or street';

  @override
  String get streetHint => 'Building or street name';

  @override
  String get areaLabel => 'Area';

  @override
  String get areaHint => 'Enter your area';

  @override
  String get areaSelectHint => 'Enter or select your area';

  @override
  String get cityLabel => 'City';

  @override
  String get cityHint => 'Enter your city';

  @override
  String get pincodeLabel => 'Pincode';

  @override
  String get pincodeHint => '6 digits';

  @override
  String get pincodeInvalid => 'Please enter a valid 6-digit pincode.';

  @override
  String get setAsDefault => 'Set as default';

  @override
  String get alreadyDefault =>
      'This is your default address. To change it, set another address as default.';

  @override
  String get alreadyDefaultOnly =>
      'This is your only address, so it stays the default. Add another address to change it.';

  @override
  String get defaultTag => 'Default';

  @override
  String get saveAddress => 'Save address';

  @override
  String get profileAddAddressTitle => 'Add your home address';

  @override
  String get profileAddAddressSub => 'So we can show workers near you.';

  @override
  String get profileAddressRequired =>
      'Please add your home address to continue.';

  @override
  String get deleteAddress => 'Delete address';

  @override
  String get deleteConfirmTitle => 'Delete this address?';

  @override
  String get deleteConfirmBody =>
      'We will schedule your account and data for deletion. You can cancel the request until it is processed.';

  @override
  String get addressSaved => 'Address saved';

  @override
  String get addressSavedOutsideCity =>
      'Address saved. Services are currently available only in Hyderabad.';

  @override
  String get addressErrLocation =>
      'We couldn\'t use your current location. Try locating again, or save to keep the address as typed.';

  @override
  String get addressDeleted => 'Address deleted';

  @override
  String get defaultUpdated => 'Default address updated';

  @override
  String get addressInUse => 'This address is used by an active booking.';

  @override
  String get addressNotFound => 'This address isn\'t available any more.';

  @override
  String get chooseArea => 'Choose your area';

  @override
  String get areasUnavailable =>
      'Couldn\'t load areas. You can type your area instead.';

  @override
  String get addressMenu => 'Address options';

  @override
  String get myAddressesTitle => 'My addresses';

  @override
  String get addressesEmptyBody => 'Workers visit the address you save here.';

  @override
  String get addressDeleteBody => 'You can add it again any time.';

  @override
  String get addressDeleteYes => 'Yes, delete';

  @override
  String get addressKeep => 'Keep address';

  @override
  String get profileEditBtn => 'Edit profile';

  @override
  String get profileSaveChanges => 'Save changes';

  @override
  String get profileMobileVerified => 'Mobile verified';

  @override
  String get profileMobileFixed => 'Mobile number (cannot be changed)';

  @override
  String get languageLabel => 'Language';

  @override
  String homeGreeting(String name) {
    return 'Namaste, $name';
  }

  @override
  String get homeGreetingNoName => 'Namaste';

  @override
  String get homeHeadline => 'Find the right help for your home';

  @override
  String get homeSubtitle => 'Nearby professionals for all your home needs.';

  @override
  String get homeExplore => 'Explore services';

  @override
  String get homePromoCleanEyebrow => 'Professional cleaning';

  @override
  String get homePromoCleanTitle => 'A cleaner, happier home';

  @override
  String get homePromoCleanBody =>
      'Deep or basic cleaning, done by trained helpers.';

  @override
  String get homePromoCleanCta => 'Cleaning helper';

  @override
  String get homePromoMaidEyebrow => 'Daily home care';

  @override
  String get homePromoMaidTitle => 'Fresh rooms, every day';

  @override
  String get homePromoMaidBody =>
      'Cleaning, utensils and basic household support.';

  @override
  String get homePromoMaidCta => 'Find a maid';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeNotifications => 'Notifications';

  @override
  String homeNotificationsUnread(int count) {
    return 'Notifications, $count unread';
  }

  @override
  String get homeFindWorkerCta => 'Find a worker for your home';

  @override
  String get homeAddAddress => 'Add address';

  @override
  String get homeAddressBanner => 'Add an address to find workers';

  @override
  String get offlineBanner => 'You are offline. Some things may not load.';

  @override
  String get homeOffline => 'You\'re offline. Showing saved info.';

  @override
  String get homeLoadFailedTitle => 'We couldn\'t load your home';

  @override
  String get homeLoadFailedBody => 'Please try again.';

  @override
  String get homeActivity => 'Your activity';

  @override
  String get homeStageInProgress => 'In progress';

  @override
  String homeBookingRef(String ref) {
    return 'Booking #$ref';
  }

  @override
  String get homeStageMatched => 'Matched';

  @override
  String get homeStageTrial => 'Trial';

  @override
  String get homeStageConfirmed => 'Confirmed';

  @override
  String get homeStageActive => 'Active';

  @override
  String get homeViewBooking => 'View booking';

  @override
  String homeInterviewWith(String name) {
    return 'Interview with $name';
  }

  @override
  String homeTrialVisitWith(String name) {
    return 'Trial visit with $name';
  }

  @override
  String get homeVideoCall => 'Video call';

  @override
  String get homeTrialVisit => 'Trial visit';

  @override
  String get homeToday => 'Today';

  @override
  String get homeTomorrow => 'Tomorrow';

  @override
  String homeStartsInMinutes(int n) {
    return 'Starts in $n min';
  }

  @override
  String homeStartsInHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours',
      one: '1 hour',
    );
    return 'Starts in $_temp0';
  }

  @override
  String homeStartsInDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days',
      one: '1 day',
    );
    return 'Starts in $_temp0';
  }

  @override
  String get homeStartingNow => 'Starting now';

  @override
  String get homeNoBookingsTitle => 'No bookings yet';

  @override
  String get homeNoBookingsBody =>
      'Find your first trusted worker in 3 simple steps';

  @override
  String get homeStep1 => 'Tell us what help you need';

  @override
  String get homeStep2 => 'Meet verified workers near you';

  @override
  String get homeStep3 => 'Book a trial with confidence';

  @override
  String get homeFindWorker => 'Find a worker';

  @override
  String get homeShortlistTitle => 'Your shortlist';

  @override
  String get homeViewShortlist => 'View shortlist';

  @override
  String homeShortlistExperience(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years yrs exp',
      one: '1 yr exp',
    );
    return '$_temp0';
  }

  @override
  String get homeViewAll => 'View all';

  @override
  String homeViewOpenBookings(int count) {
    return 'View all ($count)';
  }

  @override
  String get homeSupportShortcut => 'Need help with something?';

  @override
  String get homeSupportShortcutBody => 'Our support team is here for you.';

  @override
  String get homeTopRated => 'Top rated near you';

  @override
  String homeTopRatedCount(int count) {
    return '($count)';
  }

  @override
  String homeTopRatedJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jobs done',
      one: '1 job done',
    );
    return '$_temp0';
  }

  @override
  String get homeAttendanceTitle => 'Today\'s attendance';

  @override
  String homeAttendanceArrived(String time) {
    return 'Arrived at $time';
  }

  @override
  String get homeAttendanceNotArrived => 'Not arrived yet';

  @override
  String get homeAttendanceAbsent => 'Marked absent today';

  @override
  String get homeAttendanceLeave => 'On leave today';

  @override
  String get homeAttendanceException => 'Needs your attention';

  @override
  String get devMenuTitle => 'Developer menu';

  @override
  String get devMenuApiMode => 'API behaviour';

  @override
  String get devMenuUser => 'Customer';

  @override
  String get devMenuReturning => 'Returning';

  @override
  String get devMenuNew => 'New';

  @override
  String get discoverTitle => 'Find a worker';

  @override
  String discoverStep(int n, int total) {
    return 'Step $n of $total';
  }

  @override
  String get discoverContinue => 'Continue';

  @override
  String discoverContinueWith(String what) {
    return 'Continue with $what';
  }

  @override
  String get discoverClose => 'Close';

  @override
  String get discoverDiscardTitle => 'Discard this request?';

  @override
  String get discoverDiscardBody => 'Your answers so far will be cleared.';

  @override
  String get discoverDiscard => 'Discard';

  @override
  String get discoverKeepEditing => 'Keep editing';

  @override
  String get discoverChange => 'Change';

  @override
  String get discoverTypeCaption => 'Type';

  @override
  String get discoverLoadFailedBody => 'Check your connection and try again.';

  @override
  String get serviceHeading => 'What kind of help do you need?';

  @override
  String get serviceSub =>
      'Pick one. You can search again for other services anytime.';

  @override
  String get serviceSearchHint => 'Search services';

  @override
  String get servicePopular => 'Popular';

  @override
  String get serviceLoadFailedTitle => 'We couldn\'t load services';

  @override
  String get serviceEmptyTitle => 'No services available right now';

  @override
  String serviceNoMatch(String q) {
    return 'No services match “$q”';
  }

  @override
  String get serviceNoMatchBody =>
      'Try a different word or choose something else.';

  @override
  String get serviceSearchNoResults => 'No services found. Try another search.';

  @override
  String get serviceClearSearch => 'Clear search';

  @override
  String get engagementTitle => 'Engagement type';

  @override
  String get engagementHeading => 'How do you need them to work?';

  @override
  String get engagementSub =>
      'Choose the arrangement that suits your home. You can compare options later.';

  @override
  String get engagementLoadFailedTitle => 'We couldn\'t load options';

  @override
  String get engFullTime => 'Full-time';

  @override
  String get engFullTimeDesc => 'Works fixed hours every day at your home.';

  @override
  String get engFullTimeMeta => '6 to 10 hours · Most days';

  @override
  String get engPartTime => 'Part-time';

  @override
  String get engPartTimeDesc => 'A few set hours each day, such as mornings.';

  @override
  String get engPartTimeMeta => '2 to 5 hours · Most days';

  @override
  String get engDaily => 'Daily';

  @override
  String get engDailyDesc => 'Comes on the days you choose, for a set job.';

  @override
  String get engDailyMeta => 'Pick your days each week';

  @override
  String get engHourly => 'Hourly';

  @override
  String get engHourlyDesc => 'Pay by the hour for short or one-off jobs.';

  @override
  String get engHourlyMeta => 'Book by the hour';

  @override
  String get engLiveIn => 'Live-in';

  @override
  String get engLiveInDesc => 'Stays at your home with food and a room.';

  @override
  String get engLiveInMeta => 'Stays on site';

  @override
  String get engShift => 'Shift';

  @override
  String get engShiftDesc =>
      'Covers a set shift, such as a day or night shift.';

  @override
  String get engShiftMeta => 'Fixed shift hours';

  @override
  String get engOneTime => 'One-time';

  @override
  String get engOneTimeDesc => 'A single visit for one job, with no repeat.';

  @override
  String get engOneTimeMeta => 'Single visit';

  @override
  String get engMonthly => 'Monthly';

  @override
  String get engMonthlyDesc =>
      'Works for you every day and is paid once a month.';

  @override
  String get engMonthlyMeta => 'Monthly pay · Most days';

  @override
  String get locationTitle => 'Location';

  @override
  String get locationHeading => 'Where do you need help?';

  @override
  String get locationSub => 'We\'ll show workers who serve this area.';

  @override
  String get locationNotServed =>
      'We currently offer services only in Hyderabad. We plan to expand to more cities in the future.';

  @override
  String get locationAreaNotServed =>
      'We don\'t cover this area yet. Choose another address to continue.';

  @override
  String get locationUseCurrent => 'Use my current location';

  @override
  String get setAsDefaultSub => 'Used first when you book a worker.';

  @override
  String get labelOptional => 'optional';

  @override
  String get addressLabelName => 'Label';

  @override
  String get addressLocating => 'Finding you...';

  @override
  String get addressLocatingSub => 'Checking GPS and your service area';

  @override
  String get addressLocationFound => 'Location found';

  @override
  String get addressLocationFoundSub => 'Address details filled in for you';

  @override
  String get addressLabelHome => 'Home';

  @override
  String get addressLabelParents => 'Parent\'s Home';

  @override
  String get addressLabelOffice => 'Office';

  @override
  String get addressLabelOther => 'Other';

  @override
  String get locationUseCurrentSub => 'Uses GPS, only while you use the app';

  @override
  String get locationFinding => 'Finding your location...';

  @override
  String get locationFindingSub => 'This takes a few seconds';

  @override
  String get locationSaved => 'Saved addresses';

  @override
  String locationSavedCount(int n) {
    return '$n saved';
  }

  @override
  String get locationOffTitle => 'Location access is off';

  @override
  String get locationOffBody =>
      'Location access is turned off. Allow location permission to find your current address.';

  @override
  String get locationOpenSettings => 'Open Settings';

  @override
  String get locationForeverTitle => 'Location permission is disabled';

  @override
  String get locationForeverBody =>
      'Location permission is disabled. Enable it in your phone settings to use your current location.';

  @override
  String get locationGpsOffTitle => 'Your phone\'s location is off';

  @override
  String get locationGpsOffBody =>
      'Your phone\'s location is turned off. Please enable location services and try again.';

  @override
  String get locationGpsOffAction => 'Location Settings';

  @override
  String get locationTempTitle => 'Couldn\'t find your location';

  @override
  String get locationTempBody =>
      'We couldn\'t find your location right now. Please try again.';

  @override
  String get locationNetworkTitle => 'Couldn\'t get your address';

  @override
  String get locationNetworkBody =>
      'Unable to retrieve your address. Check your internet connection and try again.';

  @override
  String get locationRetry => 'Try again';

  @override
  String get locationChooseSaved => 'Continue manually';

  @override
  String get locationNoAddressTitle => 'Add your first address';

  @override
  String get locationNoAddressBody => 'We need it to find workers near you.';

  @override
  String get locationLoadFailedTitle => 'We couldn\'t load your addresses';

  @override
  String locationContinueTo(String area) {
    return 'Continue to $area';
  }

  @override
  String get locationMakeDefault => 'Make default';

  @override
  String get timingTitle => 'Timing';

  @override
  String get timingHeading => 'When do you need them?';

  @override
  String get timingSub =>
      'Pick a time window. You\'ll agree exact timings in the interview.';

  @override
  String get timingLoadFailedTitle => 'We couldn\'t load timing options';

  @override
  String get timingWindowLabel => 'Preferred time of day';

  @override
  String get winEarlyMorning => 'Early morning';

  @override
  String get winMorning => 'Morning';

  @override
  String get winAfternoon => 'Afternoon';

  @override
  String get winEvening => 'Evening';

  @override
  String get winNight => 'Night';

  @override
  String get winFlexible => 'Flexible';

  @override
  String get winFlexibleRange => 'Any time';

  @override
  String get winEarlyMorningPlural => 'Early mornings';

  @override
  String get winMorningPlural => 'Mornings';

  @override
  String get winAfternoonPlural => 'Afternoons';

  @override
  String get winEveningPlural => 'Evenings';

  @override
  String get winNightPlural => 'Nights';

  @override
  String get timingShiftHours => 'Shift hours';

  @override
  String get timingExactHours => 'Exact hours';

  @override
  String get timingStartTime => 'Start time';

  @override
  String get timingEndTime => 'End time';

  @override
  String get timingPickTime => 'Choose a time';

  @override
  String timingHoursPerDay(String d) {
    return '$d per day';
  }

  @override
  String get timingHoursPerDayLabel => 'Hours per day';

  @override
  String timingHoursChip(int n) {
    return '$n hrs';
  }

  @override
  String get timingDays => 'Days of the week';

  @override
  String get daysEvery => 'Every day';

  @override
  String get daysWeekdays => 'Weekdays';

  @override
  String get daysWeekends => 'Weekends';

  @override
  String daysRange(String a, String b) {
    return '$a to $b';
  }

  @override
  String get timingDate => 'Date';

  @override
  String get timingChooseDate => 'Choose a date';

  @override
  String durHours(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String durMinutes(int n) {
    return '$n min';
  }

  @override
  String get timingErrEnd => 'End time must be after the start time.';

  @override
  String timingErrShort(String d) {
    return 'Choose at least $d.';
  }

  @override
  String timingErrLong(String d) {
    return 'A shift can be at most $d.';
  }

  @override
  String get timingErrDays => 'Choose at least one day.';

  @override
  String timingDaysSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Selected: $count days',
      one: 'Selected: 1 day',
    );
    return '$_temp0';
  }

  @override
  String get timingErrDate => 'Choose a date.';

  @override
  String get timingEditSummary => 'Edit times and days';

  @override
  String get timeSheetSub => 'In 15-minute steps';

  @override
  String get timeSheetSet => 'Done';

  @override
  String get timeSheetHour => 'Hour';

  @override
  String get timeSheetMinute => 'Minute';

  @override
  String get timeSheetPeriod => 'AM or PM';

  @override
  String get dateSheetTitle => 'Select date';

  @override
  String dateSheetSet(String date) {
    return 'Set date: $date';
  }

  @override
  String get dateSheetPick => 'Select a date';

  @override
  String get startTitle => 'Start date';

  @override
  String get startHeading => 'When should they start?';

  @override
  String get startSub =>
      'Pick the first day. Workers will confirm they are free.';

  @override
  String startTomorrow(String date) {
    return 'Tomorrow, $date';
  }

  @override
  String startInDays(int n, String date) {
    return 'In $n days, $date';
  }

  @override
  String startNextMonday(String date) {
    return 'Next Monday, $date';
  }

  @override
  String get startPickAnother => 'Pick another date';

  @override
  String get startLoadFailedTitle => 'We couldn\'t load available dates';

  @override
  String startLimitNote(int n, String date) {
    return 'You can start up to $n days from today (by $date).';
  }

  @override
  String startOutsideTitle(String date) {
    return '$date isn\'t one of your selected days';
  }

  @override
  String startOutsideBody(String days) {
    return 'You chose $days. You can continue anyway, or adjust your days.';
  }

  @override
  String get startAdjustDays => 'Adjust days';

  @override
  String get calPrev => 'Previous month';

  @override
  String get calNext => 'Next month';

  @override
  String get budgetTitle => 'Budget';

  @override
  String get budgetHeading => 'What\'s your budget?';

  @override
  String get budgetSubMonthly =>
      'Set a range per month. You\'ll see exact prices before you book.';

  @override
  String get budgetSubHourly =>
      'Set a range per hour. You\'ll see exact prices before you book.';

  @override
  String get budgetPerMonth => '₹ per month';

  @override
  String get budgetPerHour => '₹ per hour';

  @override
  String guidanceTypical(String engagement, String service, String city) {
    return 'Typical for a $engagement $service in $city';
  }

  @override
  String budgetRangePerMonth(String range) {
    return '$range per month';
  }

  @override
  String budgetRangePerHour(String range) {
    return '$range per hour';
  }

  @override
  String get guidanceUse => 'Use this range';

  @override
  String get guidanceErrTitle => 'We couldn\'t load price guidance';

  @override
  String get guidanceErrBody => 'You can still enter a range below.';

  @override
  String get budgetMinimum => 'Minimum';

  @override
  String get budgetMaximum => 'Maximum';

  @override
  String get budgetMinField => 'Minimum (₹)';

  @override
  String get budgetMaxField => 'Maximum (₹)';

  @override
  String get budgetAny => 'Any budget';

  @override
  String get budgetAnyBody =>
      'You\'ll see workers at every price. Adjust anytime.';

  @override
  String get budgetFlexibleLabel => 'Flexible budget';

  @override
  String get budgetFlexibleBody => 'Show workers at every price';

  @override
  String get budgetLow =>
      'That\'s below the usual range, so you may see fewer workers. You can still continue.';

  @override
  String get budgetErrMinMax => 'Maximum must be at least the minimum.';

  @override
  String get budgetErrMissing => 'Enter a minimum and a maximum.';

  @override
  String get budgetErrHigh => 'That amount looks too high. Please check it.';

  @override
  String get budgetReview => 'Review requirement';

  @override
  String get budgetDone => 'Done';

  @override
  String get budgetSlider => 'Budget range';

  @override
  String get gapNoService => 'Choose a service first.';

  @override
  String get gapNoDescription => 'Describe the service you need.';

  @override
  String get serviceDescribeLabel => 'Describe the service you need';

  @override
  String get serviceDescribeHelp =>
      'Required. Our team uses this to find someone.';

  @override
  String get serviceDescribeInvalid => 'Remove the < and > characters.';

  @override
  String get reviewRowDescription => 'Description';

  @override
  String get resultsStaffRequestBody =>
      'Send us your request and our team will look for someone.';

  @override
  String get resultsStaffRequestCta => 'Ask us to find someone';

  @override
  String get resultsStaffRequestSent =>
      'Request sent. Our team will look for someone.';

  @override
  String get gapNoEngagement => 'Choose how you need them to work.';

  @override
  String get gapNoAddress => 'Choose an address.';

  @override
  String get gapTiming => 'Complete the timing details.';

  @override
  String get gapNoStartDate => 'Choose a start date.';

  @override
  String get gapStartDateRange =>
      'Pick a start date within the allowed window.';

  @override
  String get gapBudget => 'Check your budget.';

  @override
  String get resumeTitle => 'Resume your request';

  @override
  String resumeBody(String what, int n, int total) {
    return '$what · Step $n of $total';
  }

  @override
  String get resumeContinue => 'Continue';

  @override
  String get resumeDiscard => 'Start over';

  @override
  String resultsTitle(String category, String area) {
    return '$category near $area';
  }

  @override
  String get resultsEmptyTitle => 'No matching workers found';

  @override
  String get resultsEmptyBody =>
      'Try changing your area, timing or engagement type.';

  @override
  String get resultsEditRequirement => 'Edit requirement';

  @override
  String get resultsStale => 'Showing earlier results';

  @override
  String get resultsLoadMoreRetry => 'Couldn\'t load more. Retry';

  @override
  String workerExperienceYears(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years yrs experience',
      one: '1 yr experience',
    );
    return '$_temp0';
  }

  @override
  String workerExperienceMonths(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months experience',
      one: '1 month experience',
    );
    return '$_temp0';
  }

  @override
  String get workerExperienceUnknown => 'Experience not listed';

  @override
  String get workerNew => 'New';

  @override
  String workerRatingSemantics(String rating, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return 'Rated $rating from $_temp0';
  }

  @override
  String workerAvailableWindow(String start, String end) {
    return 'Available $start to $end';
  }

  @override
  String get filterTitle => 'Filters';

  @override
  String get filterButton => 'Filter';

  @override
  String get filterAvailability => 'Available';

  @override
  String get filterMorning => 'Morning';

  @override
  String get filterAfternoon => 'Afternoon';

  @override
  String get filterEvening => 'Evening';

  @override
  String get filterLanguage => 'Language';

  @override
  String get filterRating => 'Rating';

  @override
  String filterRatingMin(String min) {
    return '$min+ rating';
  }

  @override
  String get filterSort => 'Sort by';

  @override
  String get filterSortRating => 'Highest rated';

  @override
  String get filterExperience => 'Experience';

  @override
  String filterExperienceYears(int years) {
    return '$years+ years';
  }

  @override
  String get filterApply => 'Apply';

  @override
  String get filterReset => 'Reset';

  @override
  String filterActiveSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filters active',
      one: '1 filter active',
    );
    return '$_temp0';
  }

  @override
  String get favouriteAdd => 'Add to favourites';

  @override
  String get favouriteRemove => 'Remove from favourites';

  @override
  String get favouriteFailed => 'Couldn\'t update favourites. Try again.';

  @override
  String get favouriteRemoved => 'Removed from favourites';

  @override
  String get favouriteUndo => 'Undo';

  @override
  String get favsTitle => 'Favourites';

  @override
  String get accountSectionActivity => 'My activity';

  @override
  String get accountSectionDetails => 'Payments & profile';

  @override
  String get accountSectionHelp => 'Help & legal';

  @override
  String get accountEditProfile => 'Edit profile';

  @override
  String get accountNotifWarn =>
      'Notifications are off. You may miss worker replies.';

  @override
  String get accountNotifTurnOn => 'Turn on';

  @override
  String get accountStayLoggedIn => 'Stay logged in';

  @override
  String get accountAboutTagline => 'Find verified home workers near you.';

  @override
  String get accountVersionLabel => 'Version';

  @override
  String get favsSubtitle => 'Workers you have saved';

  @override
  String get favsFilterAll => 'All';

  @override
  String get favsRequestInterview => 'Request interview';

  @override
  String get favsEmptyTitle => 'No favourites yet';

  @override
  String get favsEmptyBody =>
      'Tap the heart on a worker to save them here, so you can come back to them later.';

  @override
  String get favsFindWorker => 'Find a worker';

  @override
  String get workerUnavailableTag => 'No longer available';

  @override
  String get workerUnavailableTitle => 'This worker is no longer available';

  @override
  String get workerUnavailableBody => 'Let\'s find another.';

  @override
  String get workerFindAnother => 'Find another worker';

  @override
  String get workerProfileTitle => 'Worker profile';

  @override
  String get workerVerifiedInfo => 'What does verified mean?';

  @override
  String get workerVerifiedSheetTitle => 'What verified means';

  @override
  String get workerVerifiedSheetBody =>
      'Verified workers have passed the identity and background checks SevaNest requires before they can appear in search. We never show ID documents or contact details.';

  @override
  String get workerGotIt => 'Got it';

  @override
  String get workerRequestInterview => 'Request interview';

  @override
  String get workerExperienceLabel => 'Experience';

  @override
  String get workerLanguagesLabel => 'Languages';

  @override
  String get workerAreasLabel => 'Areas';

  @override
  String get workerAvailabilityLabel => 'Availability';

  @override
  String get workerEngagementLabel => 'Prefers';

  @override
  String get reviewsTitle => 'Reviews';

  @override
  String get reviewsSeeAll => 'See all reviews';

  @override
  String get reviewsEmpty => 'No reviews yet';

  @override
  String get workerStartSearchTitle => 'Start a search first';

  @override
  String get workerStartSearchBody =>
      'Tell us what you need, then request an interview with this worker.';

  @override
  String get workerStartSearch => 'Start a search';

  @override
  String get reviewTitle => 'Review your request';

  @override
  String get reviewAllDone => 'All steps done';

  @override
  String get reviewHeading => 'Check your requirement';

  @override
  String get reviewSub =>
      'Make sure everything looks right before we find workers.';

  @override
  String get reviewRowService => 'Service';

  @override
  String get reviewRowEngagement => 'Engagement';

  @override
  String get reviewRowAddress => 'Address';

  @override
  String get reviewRowTiming => 'Timing';

  @override
  String get reviewRowStartDate => 'Start date';

  @override
  String get reviewRowBudget => 'Budget';

  @override
  String get reviewEdit => 'Edit';

  @override
  String get reviewSearch => 'Find workers';

  @override
  String workerMoreChip(int count) {
    return '+$count';
  }

  @override
  String reviewEditSemantics(String field) {
    return 'Edit $field';
  }

  @override
  String reviewByline(String name, String date) {
    return '$name · $date';
  }

  @override
  String get workerSkillsLabel => 'Skills';

  @override
  String get workerVerificationInProgress => 'Verification in progress';

  @override
  String get workerCannotRequestReason =>
      'You can request an interview once this worker\'s verification is complete.';

  @override
  String workerStatReviews(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return '$_temp0';
  }

  @override
  String get workerStatExperience => 'Experience';

  @override
  String workerStatYears(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years yrs',
      one: '1 yr',
    );
    return '$_temp0';
  }

  @override
  String workerStatMonths(int months) {
    return '$months mo';
  }

  @override
  String get workerStatUnknown => 'Not listed';

  @override
  String get workerShortlist => 'Shortlist';

  @override
  String get workerShortlisted => 'Shortlisted';

  @override
  String get reviewsLoadFailed => 'Couldn\'t load reviews.';

  @override
  String get logout => 'Log out';

  @override
  String get logoutConfirmTitle => 'Log out of SevaNest?';

  @override
  String get logoutConfirmBody =>
      'You will need your mobile number and a new code to log in again.';

  @override
  String get devMenuLive => 'Backend data';

  @override
  String get devMenuLiveOn => 'Live';

  @override
  String get devMenuLiveOff => 'Mock';

  @override
  String get interviewRequestTitle => 'Request an interview';

  @override
  String get interviewRescheduleTitle => 'Reschedule';

  @override
  String get interviewTypeLabel => 'What would you like?';

  @override
  String get interviewTypeInterview => 'Interview';

  @override
  String get interviewTypeTrial => 'Trial';

  @override
  String get interviewTypeInterviewHint =>
      'Talk with the worker first to see if they suit you.';

  @override
  String get interviewTypeTrialHint =>
      'Try the worker for a short visit at your home.';

  @override
  String get interviewHeadline => 'Meet before you decide';

  @override
  String get interviewPickToContinue => 'Pick a date and time to continue';

  @override
  String get interviewDateLabel => 'Pick a date';

  @override
  String get interviewDateButton => 'Choose a date';

  @override
  String get interviewSlotLabel => 'Pick a time';

  @override
  String get interviewPickDateFirst =>
      'Choose a date above to see the free times.';

  @override
  String get interviewNoSlots =>
      'No times are free on this date. Try another day.';

  @override
  String get interviewNoteLabel => 'Note for the worker (optional)';

  @override
  String get interviewNoteHint =>
      'Anything the worker should know? (optional, up to 300 characters)';

  @override
  String get interviewSubmit => 'Send request';

  @override
  String get interviewSubmitReschedule => 'Confirm new time';

  @override
  String get interviewSubmitting => 'Sending...';

  @override
  String get interviewSent => 'Request sent';

  @override
  String get interviewRescheduled => 'Time changed';

  @override
  String get interviewSlotTaken =>
      'That time is no longer available. Pick another.';

  @override
  String get interviewDetailTitle => 'Interview request';

  @override
  String get interviewsTitle => 'My interviews';

  @override
  String get interviewStatusRequested => 'Requested';

  @override
  String get interviewStatusScheduled => 'Scheduled';

  @override
  String get interviewStatusProposed => 'New time suggested';

  @override
  String get interviewStatusCompleted => 'Completed';

  @override
  String get interviewStatusCancelled => 'Cancelled';

  @override
  String get interviewStatusDeclined => 'Declined';

  @override
  String get interviewStatusConfirmed => 'Confirmed';

  @override
  String get interviewStatusNotAFit => 'Not a fit';

  @override
  String get interviewStatusUnknown => 'Updated';

  @override
  String get interviewCopyRequested => 'Waiting for the worker to respond';

  @override
  String interviewCopyProposed(String date, String time) {
    return 'The worker suggested $date, $time';
  }

  @override
  String get interviewAcceptProposal => 'Accept new time';

  @override
  String get interviewKeepOriginal => 'Keep my time';

  @override
  String get interviewProposalAccepted => 'New time accepted';

  @override
  String get interviewProposalRejected => 'Kept your original time';

  @override
  String get interviewCopyCompleted => 'Decide whether to confirm this worker';

  @override
  String get interviewCopyCancelled => 'You cancelled this request';

  @override
  String get interviewCopyDeclined => 'The worker couldn\'t take this request';

  @override
  String get interviewCopyConfirmed => 'You confirmed this worker';

  @override
  String get interviewCopyNotAFit => 'You marked this worker as not a fit';

  @override
  String get interviewCopyUnknown => 'Status updated';

  @override
  String get interviewWhenRow => 'When';

  @override
  String get interviewTypeRow => 'Type';

  @override
  String get interviewRequirementRow => 'Your requirement';

  @override
  String get interviewProgress => 'Progress';

  @override
  String get interviewCancel => 'Cancel interview';

  @override
  String get interviewCancelTitle => 'Cancel this interview?';

  @override
  String get interviewCancelBody =>
      'The worker will be told it is cancelled. You can search for another worker any time.';

  @override
  String get interviewCancelKeep => 'Keep interview';

  @override
  String get interviewCancelled => 'Request cancelled';

  @override
  String get interviewReschedule => 'Reschedule';

  @override
  String get interviewConfirmWorker => 'Confirm this worker';

  @override
  String get interviewDecline => 'This worker is not a fit';

  @override
  String get interviewSupport => 'Contact support';

  @override
  String get interviewTlRequested => 'Request sent';

  @override
  String get interviewTlScheduled => 'Interview scheduled';

  @override
  String get interviewTlCompleted => 'Interview completed';

  @override
  String get interviewTlDecision => 'Your decision';

  @override
  String get interviewsEmptyTitle => 'No interviews yet';

  @override
  String get interviewsEmptyBody =>
      'Meet a worker before you decide. Find a worker and request an interview.';

  @override
  String get interviewsFind => 'Find a worker';

  @override
  String get accountInterviews => 'Interviews & trials';

  @override
  String interviewCopyScheduled(String kind, String date, String time) {
    return '$kind on $date, $time';
  }

  @override
  String interviewWhenValue(String date, String time) {
    return '$date, $time';
  }

  @override
  String get bookingsTitle => 'My bookings';

  @override
  String get bookingsTabCurrent => 'Current';

  @override
  String get bookingsTabPast => 'Past';

  @override
  String get bookingsEmptyTitle => 'No current bookings';

  @override
  String get bookingsEmptyBody =>
      'Find a verified worker and book them in a few steps.';

  @override
  String get bookingsPastEmpty => 'No past bookings';

  @override
  String get bookingsFind => 'Find a worker';

  @override
  String get bookingsPay => 'Complete payment';

  @override
  String get bookingDetailTitle => 'Booking details';

  @override
  String get bookingStatusNewRequest => 'Request received';

  @override
  String get bookingStatusMatched => 'Worker matched';

  @override
  String get bookingStatusScheduled => 'Interview scheduled';

  @override
  String get bookingStatusInterviewDone => 'Interview done';

  @override
  String get bookingStatusPendingPayment => 'Payment due';

  @override
  String get bookingStatusConfirmed => 'Confirmed';

  @override
  String get bookingStatusActive => 'Active';

  @override
  String get bookingStatusReplacementRequested => 'Replacement requested';

  @override
  String get bookingStatusReplaced => 'Replaced';

  @override
  String get bookingStatusCompleted => 'Completed';

  @override
  String get bookingStatusCancelled => 'Cancelled';

  @override
  String get bookingStatusUnknown => 'Updated';

  @override
  String get bookingCopyNewRequest => 'We are finding a worker for you';

  @override
  String get bookingCopyMatched =>
      'A worker is matched. Schedule an interview or trial';

  @override
  String get bookingCopyScheduled => 'Interview or trial is scheduled';

  @override
  String get bookingCopyInterviewDone =>
      'Decide whether to confirm this worker';

  @override
  String get bookingCopyPendingPayment =>
      'Pay the booking fee to confirm this booking';

  @override
  String get bookingCopyConfirmed => 'Your booking is confirmed';

  @override
  String get bookingCopyActive => 'The service is under way';

  @override
  String get bookingCopyReplacementRequested =>
      'We are arranging a replacement';

  @override
  String get bookingCopyReplaced => 'This booking was replaced';

  @override
  String get bookingCopyCompleted => 'This booking is complete';

  @override
  String get bookingCopyCancelled => 'This booking was cancelled';

  @override
  String get bookingCopyUnknown => 'Status updated';

  @override
  String get bookingServiceRow => 'Service';

  @override
  String get bookingScheduleRow => 'Starts';

  @override
  String get bookingInterviewRow => 'Interview';

  @override
  String bookingInterviewRequested(String kind) {
    return '$kind requested';
  }

  @override
  String get bookingAreaRow => 'Area';

  @override
  String get bookingBudgetRow => 'Budget';

  @override
  String get bookingNoteRow => 'Note';

  @override
  String get bookingReferenceRow => 'Reference';

  @override
  String get bookingTimeline => 'Progress';

  @override
  String get bookingPayNow => 'Complete payment';

  @override
  String get bookingViewService => 'View active service';

  @override
  String get serviceStart => 'Start service';

  @override
  String get serviceComplete => 'Complete service';

  @override
  String get serviceStartQuestion => 'Has your worker arrived?';

  @override
  String serviceStartConfirm(String ref) {
    return 'Start booking #$ref only when your worker has arrived and is ready to begin.';
  }

  @override
  String get serviceCompleteQuestion => 'End this booking?';

  @override
  String serviceCompleteConfirm(String ref) {
    return 'This ends booking #$ref and stops attendance for all future days. Only continue if the entire service is finished.';
  }

  @override
  String get serviceTooEarly =>
      'You can start this service on the agreed start date.';

  @override
  String get serviceUnconfirmed =>
      'We couldn\'t confirm the change. Refresh the booking to check its status.';

  @override
  String get serviceChanged =>
      'This booking has changed. Check its latest status before continuing.';

  @override
  String get serviceInactive =>
      'This booking has no active service. Open the booking to see its current status.';

  @override
  String get serviceStartHint =>
      'You can start this service on the agreed date once your worker arrives.';

  @override
  String serviceStartsAt(String date, String time) {
    return '$date at $time IST';
  }

  @override
  String get serviceActiveList => 'Active services';

  @override
  String get bookingRate => 'Rate worker';

  @override
  String get bookingReplace => 'Request replacement';

  @override
  String get bookingCancel => 'Cancel booking';

  @override
  String get bookingReceipt => 'Receipt';

  @override
  String get bookingSupport => 'Get help';

  @override
  String get bookingConfirmWorker => 'Confirm this worker';

  @override
  String get bookingSchedule => 'Schedule interview';

  @override
  String get bookingInterviewDone => 'Interview done';

  @override
  String get bookingNotAFit => 'Not a fit';

  @override
  String get bookingPreviousLink => 'See the replaced booking';

  @override
  String get bookingPaymentDue => 'Payment due';

  @override
  String get bookingPaymentNone => 'No payment due';

  @override
  String get bookingReceiptAvailable => 'Receipt available';

  @override
  String get cancelSheetTitle => 'Cancel this booking?';

  @override
  String get cancelSheetReason => 'Why are you cancelling?';

  @override
  String get cancelReasonFound => 'I found another worker';

  @override
  String get cancelReasonPlans => 'My plans changed';

  @override
  String get cancelReasonMistake => 'I booked by mistake';

  @override
  String get cancelReasonOther => 'Other';

  @override
  String get cancelNoteHint => 'Anything you would like to add (optional)';

  @override
  String get cancelConfirm => 'Cancel booking';

  @override
  String get cancelDismiss => 'Keep booking';

  @override
  String get cancelRequested => 'Cancellation requested';

  @override
  String get confirmTitle => 'Confirm worker';

  @override
  String get confirmHeading => 'Confirm your worker';

  @override
  String get confirmSub =>
      'Check the details and pick a start date. You pay the booking fee next.';

  @override
  String get confirmStartDate => 'Start date';

  @override
  String get confirmEditRequirement => 'Edit requirement';

  @override
  String get confirmFeeRow => 'Booking fee';

  @override
  String get confirmFeeNote => 'The fee is shown on the payment step.';

  @override
  String get confirmFeeTaxNote =>
      'Taxes, if any, are confirmed on the payment step.';

  @override
  String get confirmTaxRow => 'Taxes';

  @override
  String get confirmTotalRow => 'Total today';

  @override
  String get confirmPriceDetails => 'Price details';

  @override
  String get confirmSummary => 'Your requirement';

  @override
  String get confirmButton => 'Confirm worker';

  @override
  String get confirmButtonBusy => 'Confirming...';

  @override
  String get confirmDone => 'Worker confirmed';

  @override
  String get confirmNotAllowed => 'This booking can\'t be confirmed right now.';

  @override
  String get confirmDateInvalid => 'Pick today or a later date.';

  @override
  String get confirmEarlier => 'Earlier day';

  @override
  String get confirmLater => 'Later day';

  @override
  String get confirmContinue => 'Continue to payment';

  @override
  String get confirmTkStarts => 'Starts';

  @override
  String get confirmTkAmount => 'Amount due';

  @override
  String confirmSuccessBody(String name, String date) {
    return '$name will start on $date. Pay the booking fee to lock it in.';
  }

  @override
  String bookingStartsOn(String date) {
    return 'Starts $date';
  }

  @override
  String bookingStartedOn(String date) {
    return 'Started $date';
  }

  @override
  String bookingCancelledOn(String date) {
    return 'Cancelled $date';
  }

  @override
  String get bookingPayPaid => 'Paid';

  @override
  String get bookingPayUnpaid => 'Unpaid';

  @override
  String bookingPayNowAmount(String amount) {
    return 'Pay $amount now';
  }

  @override
  String get bookingPayBannerTitle => 'Payment pending';

  @override
  String get bookingPayBannerBody => 'Pay the booking fee to lock it in';

  @override
  String get bookingHeadPay => 'One step left';

  @override
  String get bookingHeadConfirmed => 'You are all set';

  @override
  String get bookingHeadActive => 'Service in progress';

  @override
  String bookingHeadRate(String name) {
    return 'How was $name?';
  }

  @override
  String get bookingHeadCancelled => 'Booking cancelled';

  @override
  String get bookingHeadNew => 'Finding your worker';

  @override
  String get bookingHeadMatched => 'Next: set up an interview';

  @override
  String get bookingHeadScheduled => 'Your meeting is booked';

  @override
  String get bookingHeadInterviewDone => 'Your decision';

  @override
  String get bookingStatusRematched => 'Matched again';

  @override
  String get bookingCopyRef => 'Copy';

  @override
  String get bookingRefCopied => 'Reference copied';

  @override
  String bookingCopyScheduledAt(String kind, String date, String time) {
    return '$kind on $date, $time';
  }

  @override
  String bookingBudgetRange(String range, String period) {
    return '$range $period';
  }

  @override
  String get interviewWorkerNotEligible =>
      'This worker is unavailable for your request. Review your requirements or choose another worker.';

  @override
  String get interviewDuplicate =>
      'You already have an open request with this worker.';

  @override
  String get interviewComplete => 'Mark as completed';

  @override
  String get interviewSchedule => 'Choose a time';

  @override
  String bookingNextWhen(String date) {
    return '$date';
  }

  @override
  String get bookingViewInterview => 'Interview details';

  @override
  String get bookingPaymentRow => 'Payment';

  @override
  String get payTitle => 'Payment';

  @override
  String get payHeading => 'Pay the booking fee';

  @override
  String get paySub => 'This locks in your worker and your start date.';

  @override
  String get payAmountLabel => 'Amount to pay';

  @override
  String payButton(String amount) {
    return 'Pay $amount';
  }

  @override
  String get payButtonBusy => 'Opening payment…';

  @override
  String get payVerifying => 'Confirming your payment…';

  @override
  String get payVerifyingWait => 'Please wait, confirming your payment';

  @override
  String get payCancelledSnack => 'Payment cancelled. You can try again.';

  @override
  String get payLeaveTitle => 'Leave payment?';

  @override
  String get payLeaveBody => 'Your booking stays pending.';

  @override
  String get payLeaveStay => 'Stay';

  @override
  String get payLeaveConfirm => 'Leave';

  @override
  String get paySuccessTitle => 'Payment successful';

  @override
  String get paySuccessBody => 'Your booking is confirmed.';

  @override
  String payReceiptNumber(String number) {
    return 'Receipt $number';
  }

  @override
  String get payViewBooking => 'View booking';

  @override
  String get payViewReceipt => 'View receipt';

  @override
  String get payFailedTitle => 'Payment didn\'t go through';

  @override
  String get payFailedBody =>
      'We couldn\'t complete your payment. You can try again.';

  @override
  String get payFailedDebitNote =>
      'If you were charged, contact support before trying again.';

  @override
  String get payRetry => 'Try again';

  @override
  String get payGetHelp => 'Get help';

  @override
  String get payClose => 'Close';

  @override
  String get payPendingTitle => 'We\'re confirming your payment';

  @override
  String get payPendingBody =>
      'Your payment is taking longer than expected. If the amount was deducted, please don\'t pay again. We\'re checking your transaction.';

  @override
  String get payRefresh => 'Check again';

  @override
  String get payOfflineTitle => 'You\'re offline';

  @override
  String get payOfflineBody =>
      'You\'re offline. Your payment status will be checked when your connection returns. Please don\'t pay again.';

  @override
  String get payBookingPendingBody =>
      'Payment received. We\'re confirming your booking.';

  @override
  String get payViewTransaction => 'View transaction';

  @override
  String get payAgain => 'I haven\'t paid, pay again';

  @override
  String get payNotPayableTitle => 'Nothing to pay';

  @override
  String get payNotPayableBody =>
      'This booking isn\'t waiting for payment. It may already be paid.';

  @override
  String get payFeeNotConfigured =>
      'The booking fee isn\'t set up yet. Please try again later or contact support.';

  @override
  String get payRecoveredPaid => 'Your payment was received.';

  @override
  String get payRecoveredFailed => 'Your last payment didn\'t go through.';

  @override
  String get payRecoveredPending =>
      'We\'re still confirming your last payment.';

  @override
  String get payRecoveredView => 'View';

  @override
  String get accountTransactions => 'Transactions & receipts';

  @override
  String get transactionsTitle => 'Transactions';

  @override
  String get transactionsEmpty => 'No transactions yet';

  @override
  String get transactionsEmptyBody => 'Payments you make will show up here.';

  @override
  String get txnFilterAll => 'All';

  @override
  String get txnFilterPaid => 'Paid';

  @override
  String get txnFilterRefunded => 'Refunded';

  @override
  String get txnStatusCreated => 'Not paid';

  @override
  String get txnStatusPending => 'Confirming';

  @override
  String get txnStatusSucceeded => 'Paid';

  @override
  String get txnStatusFailed => 'Failed';

  @override
  String get txnStatusRefundPending => 'Refund pending';

  @override
  String get txnStatusRefunded => 'Refunded';

  @override
  String get txnStatusRefundFailed => 'Refund failed';

  @override
  String get txnRefundPendingBody =>
      'The refund for this payment has not completed yet.';

  @override
  String get txnRefundDoneBody => 'This payment has been refunded.';

  @override
  String get txnRefundFailedBody =>
      'The refund did not go through. Please contact support.';

  @override
  String get txnStatusUnknown => 'Updated';

  @override
  String get txnRowTitle => 'Booking payment';

  @override
  String get receiptTitle => 'Receipt';

  @override
  String get txnAmountRow => 'Amount';

  @override
  String get txnStatusRow => 'Status';

  @override
  String get txnReceiptRow => 'Receipt number';

  @override
  String get txnPaidOnRow => 'Paid on';

  @override
  String get txnBookingRow => 'Booking';

  @override
  String get txnMethodRow => 'Paid with';

  @override
  String get txnReferenceRow => 'Reference';

  @override
  String get txnRefundedOnRow => 'Refunded on';

  @override
  String get txnRefundAmountRow => 'Refund amount';

  @override
  String get txnMethodUpi => 'UPI';

  @override
  String get txnMethodCard => 'Card';

  @override
  String get txnMethodNetbanking => 'Net banking';

  @override
  String get txnMethodWallet => 'Wallet';

  @override
  String get txnMethodEmi => 'EMI';

  @override
  String get txnNoReceipt => 'Issued once the payment succeeds';

  @override
  String get txnNeedHelp => 'Need help with this payment?';

  @override
  String get txnRefundAmount => 'Refund amount';

  @override
  String get payPayWith => 'Pay with';

  @override
  String get payFastest => 'Fastest';

  @override
  String get payMethodUpiNote => 'Google Pay, PhonePe, Paytm and more';

  @override
  String get payMethodCardNote => 'Visa, Mastercard, RuPay';

  @override
  String get payMethodNetNote => 'All major Indian banks';

  @override
  String get payMethodWalletNote => 'Pay from your wallet balance';

  @override
  String get payMethodCardTitle => 'Debit or credit card';

  @override
  String get paySecureNote =>
      'You will choose how to pay on the next step. Payments are secure and encrypted.';

  @override
  String get payStartsRow => 'Starts';

  @override
  String get payAmountPaid => 'Amount paid';

  @override
  String get payReceiptRow => 'Receipt';

  @override
  String get txnTotalPaid => 'Total paid';

  @override
  String get txnCopy => 'Copy';

  @override
  String get txnCopied => 'Copied';

  @override
  String get txnCopyReceiptNo => 'Copy receipt number';

  @override
  String get txnCopyReference => 'Copy payment reference';

  @override
  String get txnCopyReceipt => 'Copy receipt details';

  @override
  String get txnReceiptCopied => 'Receipt details copied';

  @override
  String get txnDownloadPdf => 'Download PDF';

  @override
  String get txnPdfPreparing => 'Preparing PDF…';

  @override
  String get txnPdfSaved => 'Receipt PDF saved';

  @override
  String get txnPdfShare => 'Share';

  @override
  String get txnPdfFailed =>
      'Couldn\'t create the receipt PDF. Please try again.';

  @override
  String get txnPdfShareFailed =>
      'Couldn\'t open the share sheet. The PDF is saved on your phone.';

  @override
  String get txnPdfUnavailable =>
      'The receipt PDF is available once the payment is complete.';

  @override
  String get pdfReceiptHeading => 'Payment receipt';

  @override
  String get pdfTotalPaid => 'Total paid';

  @override
  String get pdfStatusRow => 'Payment status';

  @override
  String get pdfWorkerRow => 'Worker';

  @override
  String get pdfServiceRow => 'Service';

  @override
  String get pdfBookingTypeRow => 'Booking type';

  @override
  String get pdfStartDateRow => 'Start date';

  @override
  String get pdfFooter =>
      'This is a system-generated receipt from SevaNest. Verified Help. Trusted Homes.';

  @override
  String get serviceTitle => 'Active service';

  @override
  String get serviceNoneTitle => 'No active service';

  @override
  String get serviceNoneBody => 'When a worker starts, you\'ll see them here.';

  @override
  String get servicePickTitle => 'Which service?';

  @override
  String serviceSince(String date) {
    return 'Since $date';
  }

  @override
  String get serviceTodayTitle => 'Today';

  @override
  String get serviceTodayNone => 'Not recorded yet';

  @override
  String get serviceTodayUnavailable => 'Couldn\'t load today\'s status';

  @override
  String serviceMonthTitle(int recorded) {
    return 'This month · $recorded recorded';
  }

  @override
  String get serviceBookingLink => 'Booking details';

  @override
  String get serviceSupport => 'Report an issue';

  @override
  String get attendanceTitle => 'Attendance';

  @override
  String get attendanceEmpty =>
      'No updates yet. You\'ll see your worker\'s status here.';

  @override
  String get attendanceLoadMore => 'Load more';

  @override
  String get attendancePresent => 'Present';

  @override
  String get attendanceAbsent => 'Absent';

  @override
  String get attendanceException => 'Exception';

  @override
  String get attendanceUnknown => 'Updated';

  @override
  String get attendanceByWorker => 'Recorded by the worker';

  @override
  String get attendanceByCustomer => 'Recorded by you';

  @override
  String get attendanceByAdmin => 'Recorded by an administrator';

  @override
  String get historyTitle => 'Service history';

  @override
  String get historyEmptyTitle => 'No past services yet';

  @override
  String get historyEmptyBody =>
      'Completed and cancelled services will show up here.';

  @override
  String get historySectionCurrent => 'Current';

  @override
  String get historySectionCompleted => 'Completed';

  @override
  String get historySectionCancelled => 'Cancelled & replaced';

  @override
  String get historySectionReplaced => 'Replaced';

  @override
  String get historyRate => 'Rate';

  @override
  String historyRatedLabel(int score, int max) {
    return 'You rated $score out of $max';
  }

  @override
  String get accountHistory => 'Service history';

  @override
  String get ratingTitle => 'Rate your worker';

  @override
  String get ratingQuestion => 'How was your worker?';

  @override
  String get ratingTapHint => 'Tap a star to rate';

  @override
  String ratingStarLabel(int n, int max) {
    return '$n out of $max';
  }

  @override
  String get notifSettingsTitle => 'Notification settings';

  @override
  String get notifSettingsBody =>
      'Choose which alerts pop up while you use the app. System notifications are managed in your phone\'s settings.';

  @override
  String get notifCatBookings => 'Bookings and interviews';

  @override
  String get notifCatPayments => 'Payments and refunds';

  @override
  String get notifCatReplacements => 'Replacements';

  @override
  String get notifCatSupport => 'Support tickets';

  @override
  String get policyLink => 'Cancellation and refund policy';

  @override
  String get policyCancellationTitle => 'Cancellation';

  @override
  String get policyRefundTitle => 'Refunds';

  @override
  String get policyReadMore => 'Read more';

  @override
  String get policyUnavailable =>
      'Cancellation and refund policy information is currently unavailable.';

  @override
  String get policySectionUnavailable =>
      'This information is currently unavailable.';

  @override
  String get repNeededFrom => 'Needed from (optional)';

  @override
  String get repNeededFromPick => 'Pick a date';

  @override
  String get repNeededFromClear => 'Clear date';

  @override
  String get repNeededFromNote =>
      'For our team\'s information. It does not change the replacement\'s start date.';

  @override
  String get ratingTagsGood => 'What went well?';

  @override
  String get ratingTagsBad => 'What went wrong?';

  @override
  String get ratingTagPunctual => 'Punctual';

  @override
  String get ratingTagPolite => 'Polite';

  @override
  String get ratingTagSkilled => 'Skilled';

  @override
  String get ratingTagClean => 'Clean work';

  @override
  String get ratingTagTrustworthy => 'Trustworthy';

  @override
  String get ratingTagLate => 'Late';

  @override
  String get ratingTagRude => 'Rude';

  @override
  String get ratingTagPoorWork => 'Poor quality work';

  @override
  String get ratingTagUnreliable => 'Unreliable';

  @override
  String get ratingReviewLabel => 'Add a comment';

  @override
  String get ratingReviewHint => 'Tell others about your experience';

  @override
  String get ratingReviewNote =>
      'Your review helps other families choose. Don\'t share phone numbers or personal details.';

  @override
  String get ratingSubmit => 'Submit rating';

  @override
  String get ratingSkip => 'Skip for now';

  @override
  String get ratingThanksTitle => 'Thanks for your feedback';

  @override
  String get ratingThanksBody =>
      'Your rating helps other families choose with confidence.';

  @override
  String get ratingDone => 'Back to booking';

  @override
  String get ratingAlreadyTitle => 'You\'ve already rated this service';

  @override
  String get ratingNotEligibleTitle => 'You can\'t rate this service yet';

  @override
  String get ratingNotEligibleBody =>
      'You can rate a worker once the service is completed.';

  @override
  String get ratingScaleError =>
      'That rating isn\'t on the scale. Please choose again.';

  @override
  String get repRequestTitle => 'Request replacement';

  @override
  String get repStatusTitle => 'Replacement status';

  @override
  String get repHeadline => 'Let\'s find you a better match';

  @override
  String get repIntro =>
      'Tell us what went wrong. We\'ll review your request and suggest alternatives.';

  @override
  String get repWhy => 'Why do you want a replacement?';

  @override
  String get repRequired => 'Required';

  @override
  String get repOptional => 'Optional';

  @override
  String get repReasonNotOnTime => 'Not arriving on time';

  @override
  String get repReasonFrequentAbsences => 'Frequent absences';

  @override
  String get repReasonWorkQuality => 'Work quality is not good';

  @override
  String get repReasonBehaviour => 'Behaviour concern';

  @override
  String get repReasonScheduleChanged => 'Schedule no longer suits';

  @override
  String get repReasonWorkerLeft => 'Worker left or can\'t continue';

  @override
  String get repReasonSafety => 'Safety or trust concern';

  @override
  String get repReasonOther => 'Other';

  @override
  String get repMore => 'Tell us more';

  @override
  String get repNotesHint => 'Anything we should know?';

  @override
  String get repNotesNote => 'Don\'t share phone numbers or personal details.';

  @override
  String get repNotesRequired => 'Please tell us what happened';

  @override
  String get repNextTitle => 'What happens next';

  @override
  String get repNext1 => 'We review your request';

  @override
  String get repNext2 => 'We suggest verified alternatives';

  @override
  String get repNext3 => 'You choose, and a new booking is created';

  @override
  String get repStaysActive =>
      'Your current booking stays active until you choose a replacement.';

  @override
  String get repChooseReasonHint => 'Choose a reason to continue';

  @override
  String get repNoteHint => 'Tell us what happened to continue';

  @override
  String get repSubmit => 'Request replacement';

  @override
  String get repSubmitting => 'Submitting...';

  @override
  String get repOfflineBanner => 'You\'re offline. Your answers are kept.';

  @override
  String get repOfflineHint => 'Connect to the internet to submit';

  @override
  String get repConfirmTitle => 'Request a replacement?';

  @override
  String get repConfirmBody => 'Our team will review it.';

  @override
  String get repConfirmYes => 'Yes, send request';

  @override
  String get repGoBack => 'Go back';

  @override
  String get repErrTitle => 'We couldn\'t submit your request';

  @override
  String get repErrBody => 'Your details are saved. Please try again.';

  @override
  String get repTryAgain => 'Try again';

  @override
  String get repNotEligibleTitle =>
      'Replacement isn\'t available for this booking';

  @override
  String get repNotEligibleBody =>
      'If you think this is a mistake, our support team can help.';

  @override
  String get repSafetyTitle => 'If you feel unsafe, contact us right away.';

  @override
  String get repSafetyBody => 'Our support team can help you with priority.';

  @override
  String get repSafetyBtn => 'Talk to support now';

  @override
  String get repSent => 'Request sent';

  @override
  String get repReceivedTitle => 'Request received';

  @override
  String get repReceivedBody =>
      'We\'ll review it and suggest alternatives. You can check the status here any time.';

  @override
  String get repRowRequest => 'Request';

  @override
  String get repRowReason => 'Reason';

  @override
  String get repRowStatus => 'Status';

  @override
  String get repTrack => 'Track request';

  @override
  String get repBackBooking => 'Back to booking';

  @override
  String get repStatusRequested => 'Under review';

  @override
  String get repStatusApproved => 'Approved';

  @override
  String get repStatusRejected => 'Not approved';

  @override
  String get repStatusCancelled => 'Cancelled';

  @override
  String get repStatusCompleted => 'Completed';

  @override
  String get repStatusUnknown => 'Updated';

  @override
  String get repBannerReviewTitle => 'We\'re reviewing your request';

  @override
  String get repBannerReviewBody =>
      'You will hear from us within one working day.';

  @override
  String get repBannerFindingTitle => 'Finding alternatives for you';

  @override
  String get repBannerFindingBody =>
      'Your request is approved. Pull down to refresh.';

  @override
  String get repBannerReadyTitle => 'Workers ready for you';

  @override
  String get repBannerReadyBody => 'Choose one to continue.';

  @override
  String get repBannerScheduledTitle => 'Replacement confirmed';

  @override
  String repBannerScheduledBody(String date) {
    return 'Your new booking is set to start on $date. Open it to follow the next steps.';
  }

  @override
  String get repBannerCompleteTitle => 'Replacement complete';

  @override
  String get repBannerCompleteBody =>
      'Your new booking has been created. Open it to follow the next steps.';

  @override
  String get repBannerRejectedTitle => 'We couldn\'t take this request forward';

  @override
  String get repBannerRejectedBody =>
      'Please contact support, or find a worker yourself.';

  @override
  String get repBannerCancelledTitle => 'Request cancelled';

  @override
  String get repBannerUnknownTitle => 'Updated';

  @override
  String repRequestNo(String ref) {
    return 'Request #$ref';
  }

  @override
  String get repTagCurrent => 'Current engagement';

  @override
  String get repTagPrevious => 'Previous engagement';

  @override
  String repSubmitted(String when) {
    return 'Submitted $when';
  }

  @override
  String get repCopyId => 'Copy request ID';

  @override
  String get repCopied => 'Request ID copied';

  @override
  String get repTeamNote => 'Note from our team';

  @override
  String get repProgress => 'Progress';

  @override
  String get repStepReceived => 'Request sent';

  @override
  String get repStepReview => 'Team review';

  @override
  String get repStepReady => 'New workers for you';

  @override
  String get repStepChoose => 'You choose a worker';

  @override
  String get repStepStarts => 'Replacement starts';

  @override
  String get repStepRejected => 'Request not approved';

  @override
  String get repStepCancelled => 'Request cancelled';

  @override
  String get repStepCancelledSub => 'Your current worker continues.';

  @override
  String get repChipDone => 'Done';

  @override
  String get repChipNow => 'In progress';

  @override
  String get repChipUpcoming => 'Upcoming';

  @override
  String get repChipCancelled => 'Cancelled';

  @override
  String get repChooseTitle => 'Choose a replacement';

  @override
  String get repChooseSub =>
      'Choose the worker you\'d like from these options.';

  @override
  String get repViewProfile => 'View profile';

  @override
  String get repSelectHint => 'Select a worker to continue';

  @override
  String get repConfirm => 'Confirm replacement';

  @override
  String get repSelectTitle => 'Confirm this replacement?';

  @override
  String get repSelectBody =>
      'A new booking will be created with the worker you chose, and your current booking will be marked as replaced. The new booking then follows the usual steps.';

  @override
  String get repSelectYes => 'Yes, confirm';

  @override
  String get repSelectGone =>
      'That worker is no longer available. Please choose another.';

  @override
  String get repSelectSame =>
      'That is your current worker. Please choose someone else.';

  @override
  String get repChanged =>
      'This request has changed. Here is its latest status.';

  @override
  String get repRequestAgain => 'Request a new replacement';

  @override
  String get repSelectFail =>
      'We couldn\'t confirm the replacement. Please try again.';

  @override
  String get repOfflineContinue => 'Connect to the internet to continue.';

  @override
  String get repWithdraw => 'Withdraw request';

  @override
  String get repWithdrawTitle => 'Cancel this request?';

  @override
  String get repWithdrawBody =>
      'Your current worker continues and your booking stays as it is.';

  @override
  String get repWithdrawYes => 'Yes, cancel request';

  @override
  String get repKeep => 'Keep request';

  @override
  String get repWithdrawFail =>
      'We couldn\'t cancel the request. Please try again.';

  @override
  String get repViewBooking => 'View booking';

  @override
  String get repViewOld => 'View previous booking';

  @override
  String get repFindWorker => 'Find a worker';

  @override
  String get repNeedHelp => 'Need help?';

  @override
  String get repLoadErrTitle => 'We couldn\'t load this request';

  @override
  String get repLoadErrBody => 'Please check your connection and try again.';

  @override
  String get repChainTitle => 'Replacement history';

  @override
  String repChainEntry(int n, String status) {
    return '$n. $status';
  }

  @override
  String get repChainThis => 'This booking';

  @override
  String get repViewRequest => 'View replacement request';

  @override
  String get supTitle => 'Support';

  @override
  String get supHeadline => 'How can we help?';

  @override
  String get supSubtitle => 'You\'ll be notified in the app when we reply.';

  @override
  String get supSafetyTitle => 'Feeling unsafe or facing an emergency?';

  @override
  String get supSafetyBody =>
      'Call local emergency services first, then tell us.';

  @override
  String get supSafetyBtn => 'Report a safety issue';

  @override
  String get supQuickHelp => 'Quick help';

  @override
  String get supLoadErrorTitle => 'We couldn\'t load support';

  @override
  String get supLoadErrorBody => 'Please try again.';

  @override
  String get supOfflineBanner => 'You\'re offline. Tickets need a connection.';

  @override
  String get supOfflineHint => 'Connect to the internet to create a ticket.';

  @override
  String get supCreate => 'Create a ticket';

  @override
  String get supContactUs => 'Contact us';

  @override
  String get supCall => 'Call support';

  @override
  String get supEmail => 'Email support';

  @override
  String get supContactNA => 'Not available right now';

  @override
  String supContactFailed(String value) {
    return 'We couldn\'t open an app for $value.';
  }

  @override
  String get supContactCopy => 'Copy';

  @override
  String get supYourTickets => 'Your tickets';

  @override
  String get supNoTickets => 'No tickets yet';

  @override
  String get supNoTicketsBody => 'When you raise a ticket it appears here.';

  @override
  String get supTicketsError => 'We couldn\'t load your tickets.';

  @override
  String get supLoadMore => 'Load more';

  @override
  String supUpdated(String when) {
    return 'Updated $when';
  }

  @override
  String get tkStatusOpen => 'Open';

  @override
  String get tkStatusInProgress => 'In progress';

  @override
  String get tkStatusClosed => 'Closed';

  @override
  String get tkStatusUnknown => 'Updated';

  @override
  String get supRaise => 'Raise a ticket';

  @override
  String get supFilterLabel => 'Filter tickets';

  @override
  String get supNoOpen => 'No open tickets';

  @override
  String get supNoClosed => 'No closed tickets';

  @override
  String get tkNewHeading => 'What do you need help with?';

  @override
  String get tkNewCategory => 'Category';

  @override
  String get tkNewCategoryHint => 'Choose a category';

  @override
  String get tkNewMore => 'Tell us more';

  @override
  String get tkNewDescLabel => 'Description';

  @override
  String tkNewDescPlaceholder(int min) {
    return 'Describe what happened (at least $min characters)';
  }

  @override
  String get tkNewRelatedTo => 'Related to (optional)';

  @override
  String get tkNewOtherReason => 'Other Help Reason (required)';

  @override
  String get tkNewOtherReasonHint => 'What do you need help with?';

  @override
  String get tkNewOtherReasonMissing => 'Enter the other help reason.';

  @override
  String tkNewOtherReasonTooLong(int max) {
    return 'Keep the reason to $max characters or fewer.';
  }

  @override
  String get tkdTitle => 'Ticket';

  @override
  String get tkdRaised => 'Raised';

  @override
  String get tkdRelatedTo => 'Related to';

  @override
  String get tkdConversation => 'Conversation';

  @override
  String get tkdYou => 'You';

  @override
  String get tkNewTitle => 'New ticket';

  @override
  String get tkNewAbout => 'What is this about?';

  @override
  String get tkNewRelated => 'Related booking (optional)';

  @override
  String get tkNewRelatedHint => 'Choose a booking';

  @override
  String get tkNewRelatedHelp => 'Attach one so we can help faster.';

  @override
  String tkNewAttached(String ref) {
    return 'Attached: Booking #$ref';
  }

  @override
  String get tkNewRemove => 'Remove';

  @override
  String get tkNewPickerTitle => 'Related booking';

  @override
  String get tkNewPickerSub => 'Recent bookings';

  @override
  String get tkNewPickerNone => 'None';

  @override
  String get tkNewPickerEmpty => 'You don\'t have any bookings yet.';

  @override
  String get tkNewDescribe => 'Describe the problem';

  @override
  String get tkNewDescribeHint =>
      'What happened? Include dates and times if you can.';

  @override
  String get tkNewDescribeShort => 'Please add a little more detail';

  @override
  String get tkNewPrivacy => 'Don\'t share OTPs, card numbers or passwords.';

  @override
  String get tkNewNotified => 'You\'ll be notified in the app when we reply.';

  @override
  String get tkNewSubmit => 'Submit ticket';

  @override
  String get tkNewSubmitting => 'Submitting…';

  @override
  String get tkNewTryAgain => 'Try again';

  @override
  String get tkNewHintCategory => 'Choose a category to continue';

  @override
  String get tkNewHintDescribe => 'Describe the problem to continue';

  @override
  String get tkNewHintMore => 'Add a little more detail to continue';

  @override
  String get tkNewHintOffline => 'Connect to the internet to submit';

  @override
  String get tkNewErrTitle => 'We couldn\'t submit your ticket';

  @override
  String get tkNewErrBody => 'Your details are saved. Please try again.';

  @override
  String get tkNewOfflineBanner => 'You\'re offline. Your details are saved.';

  @override
  String get tkNewCategoriesError => 'We couldn\'t load the categories.';

  @override
  String get tkNewCategoriesSignIn =>
      'Your sign-in has expired. Sign in again to load the categories.';

  @override
  String get tkNewSafetyUnavailableTitle => 'Safety category unavailable';

  @override
  String get tkNewSafetyUnavailableBody =>
      'If you are in immediate danger, call local emergency services first. To send this ticket you have to choose another category yourself.';

  @override
  String get interviewCallWorker => 'Call worker';

  @override
  String get interviewCallAfterConfirm =>
      'You can call the worker once the interview is confirmed.';

  @override
  String get interviewPhoneUnavailable =>
      'We don\'t have a phone number for this worker. Your interview time is unchanged. Contact support if you need to reach them.';

  @override
  String get interviewDetailsTitle => 'About the job';

  @override
  String get interviewDetailsService => 'Service';

  @override
  String get interviewDetailsEngagement => 'Type of work';

  @override
  String get interviewDetailsAddress => 'Address';

  @override
  String get tkNewDupTitle =>
      'You already have an open ticket for this booking';

  @override
  String get tkNewDupOpen => 'Open that ticket';

  @override
  String get tkNewSafetyTitle => 'Your safety comes first';

  @override
  String get tkNewSafetyBody =>
      'If you are in immediate danger, call local emergency services first.';

  @override
  String get tkNewCreatedTitle => 'Ticket created';

  @override
  String get tkNewCreatedBody =>
      'We\'ve got your request. You\'ll hear from us soon.';

  @override
  String get tkNewView => 'View ticket';

  @override
  String get tkNewBack => 'Back to support';

  @override
  String tkNewRef(String ref) {
    return 'Ticket #$ref';
  }

  @override
  String get tkNewCategoryGone =>
      'That category is no longer available. Please choose another.';

  @override
  String get tkNewBookingGone =>
      'We couldn\'t find that booking. Remove it and try again.';

  @override
  String tkdMeta(String created, String updated) {
    return 'Created $created · Updated $updated';
  }

  @override
  String tkdBooking(String ref) {
    return 'Booking #$ref';
  }

  @override
  String tkdEventCreated(String time) {
    return 'Ticket created · $time';
  }

  @override
  String tkdEventStatus(String status, String time) {
    return 'Status changed to $status · $time';
  }

  @override
  String tkdEventClosed(String time) {
    return 'Ticket closed · $time';
  }

  @override
  String get tkdSupportName => 'SevaNest Support';

  @override
  String get tkdWorkerName => 'Worker';

  @override
  String get tkdReplyHint => 'Write a reply';

  @override
  String get tkdSend => 'Send';

  @override
  String get tkdPrivacy => 'Don\'t share OTPs, PINs or card numbers.';

  @override
  String get tkdFailed => 'Failed';

  @override
  String get tkdRetry => 'Retry';

  @override
  String get tkdDismiss => 'Remove';

  @override
  String get tkdClosedBar => 'This ticket is closed.';

  @override
  String get tkdClosedNew => 'Create a new ticket';

  @override
  String get tkdResolutionTitle => 'Ticket closed';

  @override
  String get tkdLoadErrorTitle => 'We couldn\'t load this ticket';

  @override
  String get tkdLoadErrorBody => 'Check your connection and try again.';

  @override
  String get tkdOffline => 'You\'re offline. Reconnect to send messages.';

  @override
  String get tkdClosedErr =>
      'This ticket was closed, so your message wasn\'t sent.';

  @override
  String get tkdSending => 'Sending…';

  @override
  String get tkdGone => 'This ticket is no longer available.';

  @override
  String get safetyMenu => 'More options';

  @override
  String get safetyReport => 'Report this worker';

  @override
  String get safetyBlock => 'Block this worker';

  @override
  String get safetyReportTitle => 'Report a problem';

  @override
  String get safetyReportWhat => 'What went wrong?';

  @override
  String get safetyReasonNoShow => 'Didn\'t show up';

  @override
  String get safetyReasonMisconduct => 'Misconduct';

  @override
  String get safetyReasonHarassment => 'Harassment';

  @override
  String get safetyReasonTheft => 'Theft';

  @override
  String get safetyReasonFraud => 'Fraud or cheating';

  @override
  String get safetyReasonSafety => 'Safety concern';

  @override
  String get safetyReasonOther => 'Other';

  @override
  String get safetyNote => 'Tell us what happened';

  @override
  String get safetyNoteHint => 'Optional. Only our team reads this.';

  @override
  String get safetyAlsoBlock => 'Also block this worker';

  @override
  String get safetySubmit => 'Submit report';

  @override
  String get safetySubmitting => 'Submitting…';

  @override
  String get safetyThanks => 'Thanks, our team will review this';

  @override
  String get safetyEmergency =>
      'If you\'re in immediate danger, call local emergency services first.';

  @override
  String get safetyBlockTitle => 'Block this worker?';

  @override
  String get safetyBlockBody =>
      'You won\'t be matched with this worker again. They won\'t appear in your search or shortlist.';

  @override
  String get safetyBlockYes => 'Block';

  @override
  String get safetyBlocked => 'Worker blocked';

  @override
  String get safetyNotFound => 'We couldn\'t find that worker.';

  @override
  String get notifTitle => 'Notifications';

  @override
  String get notifTabAll => 'All';

  @override
  String get notifTabUnread => 'Unread';

  @override
  String get notifMarkAll => 'Mark all read';

  @override
  String get notifMarkedUnread => 'Marked as unread';

  @override
  String get notifNew => 'New';

  @override
  String get notifEmptyTitle => 'No notifications yet';

  @override
  String get notifEmptyBody =>
      'Updates about your bookings, payments and support will appear here.';

  @override
  String get notifUnreadEmptyTitle => 'No unread notifications';

  @override
  String get notifUnreadEmptyBody => 'You\'re all caught up.';

  @override
  String get notifUnreadStaleBody => 'Try again to load them.';

  @override
  String get notifViewAll => 'View all notifications';

  @override
  String get notifCaughtUp => 'You\'re all caught up';

  @override
  String get notifErrTitle => 'We couldn\'t load your notifications';

  @override
  String get notifErrBody => 'Check your connection and try again.';

  @override
  String get notifOfflineBanner =>
      'You\'re offline. Showing saved notifications.';

  @override
  String get notifOffTitle => 'Notifications are turned off';

  @override
  String get notifOffBody =>
      'Turn them on so you don\'t miss interview and payment updates.';

  @override
  String get notifOpenSettings => 'Open settings';

  @override
  String get notifFallbackTitle => 'Update';

  @override
  String notifUnreadCount(int count) {
    return '$count unread';
  }

  @override
  String get notifNoUnread => 'No unread updates';

  @override
  String get backToHome => 'Back to home';

  @override
  String get serviceScheduleRow => 'Schedule';

  @override
  String get serviceLocationRow => 'Location';

  @override
  String get serviceBookingRow => 'Booking';

  @override
  String get serviceViewBooking => 'View booking details';

  @override
  String get notifAccountTitle => 'Notifications';

  @override
  String get notifAccountOn => 'On';

  @override
  String get notifAccountOff => 'Off';

  @override
  String get notifAccountNotAsked => 'Not turned on';

  @override
  String get accountSupport => 'Support';

  @override
  String get notifBannerOpen => 'Open notification';

  @override
  String get linkUnavailableTitle => 'This item isn\'t available';

  @override
  String get linkUnavailableBody =>
      'It may have been removed, or you may not have access to it.';

  @override
  String get linkGoHome => 'Go to Home';

  @override
  String get agoNow => 'Just now';

  @override
  String agoMinutes(int n) {
    return '$n min ago';
  }

  @override
  String agoHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String agoDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String get attendanceLate => 'Late';

  @override
  String get attendanceLeave => 'On leave';

  @override
  String get attendanceHalfDay => 'Half day';

  @override
  String get serviceStartAction => 'Start service';

  @override
  String get serviceStartTitle => 'Start the service?';

  @override
  String get serviceStartBody => 'This marks your service as active.';

  @override
  String get serviceStarted => 'Service started.';

  @override
  String get serviceCompleteAction => 'Complete service';

  @override
  String get serviceCompleteTitle => 'Complete the service?';

  @override
  String get serviceCompleteBody =>
      'This marks your service as completed and ends it.';

  @override
  String get serviceCompleted => 'Service completed.';

  @override
  String get serviceActionKeep => 'Not now';

  @override
  String get serviceStartTooEarly => 'It\'s too early to start this service.';

  @override
  String serviceStartTooEarlyOn(String date) {
    return 'It\'s too early to start this service. Its start date is $date.';
  }

  @override
  String get serviceActionUnconfirmed =>
      'We couldn\'t confirm that. Check the booking status before trying again.';

  @override
  String get attendanceReportedByYou => 'Reported by you';

  @override
  String attendanceCheckIn(String time) {
    return 'In $time';
  }

  @override
  String attendanceCheckOut(String time) {
    return 'Out $time';
  }

  @override
  String serviceScheduled(String window) {
    return 'Scheduled $window';
  }

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyFilterYear => 'Year';

  @override
  String get historyFilterCategory => 'Service';

  @override
  String get historyFilterStatus => 'Status';

  @override
  String get historySearchHint => 'Search services';

  @override
  String historySummaryLine(int services, int workers, String spent) {
    return '$services services · $workers workers · $spent total spent';
  }

  @override
  String get historyNoMatch => 'No services match these filters.';

  @override
  String get bookingHireAgain => 'Hire again';

  @override
  String get safetyInProgress =>
      'Still sending your last request. Please try again in a moment.';

  @override
  String get rebookFailed => 'Couldn\'t start a new booking. Please try again.';

  @override
  String get rebookNotAllowed =>
      'Only a completed booking can be booked again.';

  @override
  String get rebookWorkerUnavailable =>
      'This worker isn\'t available right now.';

  @override
  String get rebookWorkerNotEligible =>
      'This worker can\'t take a new booking right now.';

  @override
  String get rebookDuplicate =>
      'You already have an open booking with this worker.';

  @override
  String get serviceReportMissing => 'Report a missing day';

  @override
  String get exceptionTitle => 'Report a missing day';

  @override
  String get exceptionHint =>
      'Pick a day your worker didn\'t record and tell us what happened.';

  @override
  String get exceptionDate => 'Day';

  @override
  String get exceptionNote => 'What happened';

  @override
  String get exceptionSubmit => 'Send report';

  @override
  String get exceptionExists => 'That day already has an entry.';

  @override
  String get exceptionInactive =>
      'You can only report a missing day while the service is active.';

  @override
  String get exceptionKeyReused =>
      'The previous request was for a different report. Check the date and note, then send again.';

  @override
  String get exceptionSent => 'Thanks, we\'ve recorded it.';

  @override
  String ratingReviewTooLong(int max) {
    return 'Your review is too long. Please shorten it to $max characters.';
  }

  @override
  String get accountShortlist => 'Shortlist';

  @override
  String get accountBookings => 'My bookings';

  @override
  String get accountLanguage => 'Language';

  @override
  String get accountTerms => 'Terms of Service';

  @override
  String get accountPrivacy => 'Privacy Policy';

  @override
  String get accountAbout => 'About SevaNest';

  @override
  String accountVersion(String version) {
    return 'Version $version';
  }

  @override
  String get accountLegalUnavailable =>
      'Not available yet. We\'ll publish this soon.';

  @override
  String get accountLanguageFailed =>
      'Couldn\'t change the language. Please try again.';

  @override
  String get gateUpdateTitle => 'Update required';

  @override
  String get gateUpdateBody =>
      'This version of SevaNest is no longer supported. Please update the app to continue.';

  @override
  String get gateUpdateBtn => 'Update';

  @override
  String get gateMaintTitle => 'We will be right back';

  @override
  String get gateMaintBody =>
      'SevaNest is down for maintenance. Please try again in a little while.';

  @override
  String get gateRetryFailed => 'Could not check right now. Please try again.';

  @override
  String get gateDevOff => 'Dev: switch off';

  @override
  String get devMenuGate => 'Launch gate';

  @override
  String get devMenuGateUpdate => 'Force update';

  @override
  String get devMenuGateMaint => 'Maintenance';

  @override
  String get legalConsentTitle => 'Accept our terms';

  @override
  String get legalConsentBody =>
      'To continue, please accept the latest Terms of Service and Privacy Policy.';

  @override
  String get legalConsentAccept => 'Accept and continue';

  @override
  String get legalConsentUnavailable =>
      'Terms and privacy documents aren\'t available yet. Please try again later.';

  @override
  String get legalConsentFailed =>
      'Couldn\'t save your acceptance. Please try again.';

  @override
  String get accountDelete => 'Delete account';

  @override
  String get deleteTitle => 'Delete your account?';

  @override
  String get deleteConfirmButton => 'Request deletion';

  @override
  String get deleteStatusTitle => 'Account deletion';

  @override
  String deleteStatusRequested(String date) {
    return 'Deletion requested on $date. We\'ll let you know when it\'s done.';
  }

  @override
  String get deleteStatusNone => 'No deletion request.';

  @override
  String get deleteStatusCompleted => 'Your account has been deleted.';

  @override
  String get deleteCancelRequest => 'Cancel request';

  @override
  String get deleteFailed =>
      'Couldn\'t update your deletion request. Please try again.';

  @override
  String get homeDeliveringTo => 'YOUR SPOT';

  @override
  String get homeSearchHint => 'Search \'Cook\', \'House maid\'';

  @override
  String get homeHelpTitle => 'What kind of help do you need?';

  @override
  String get homeFeatured => 'Featured for your home';

  @override
  String get homeWhyTitle => 'Why families choose SevaNest';

  @override
  String get homeWhy1 => 'Verified professionals near you';

  @override
  String get homeWhy2 => 'Video interview before you hire';

  @override
  String get homeWhy3 => 'Replacement if it is not a fit';

  @override
  String get homeHowTitle => 'How SevaNest works';

  @override
  String get homeHow1Title => 'Choose a service';

  @override
  String get homeHow1Body => 'Pick the help you need and your schedule.';

  @override
  String get homeHow2Title => 'Meet your match';

  @override
  String get homeHow2Body => 'Interview by video call, then a trial visit.';

  @override
  String get homeHow3Title => 'Start with confidence';

  @override
  String get homeHow3Body => 'Track attendance and activity at home.';

  @override
  String get homeHow4Title => 'Pay securely';

  @override
  String get homeHow4Body => 'Rate your worker and get support anytime.';

  @override
  String get homePromoCookEyebrow => 'Home cooking';

  @override
  String get homePromoCookTitle => 'Meals made at home';

  @override
  String get homePromoCookBody => 'Breakfast, lunch and dinner preparation.';

  @override
  String get homePromoCookCta => 'Find a cook';

  @override
  String get homePromoDriverEyebrow => 'Driver';

  @override
  String get homePromoDriverTitle => 'Ready when you are';

  @override
  String get homePromoDriverBody =>
      'Personal or family driver, temporary driver.';

  @override
  String get homePromoDriverCta => 'Find a driver';

  @override
  String get homePromoBabyEyebrow => 'Babysitter';

  @override
  String get homePromoBabyTitle => 'Gentle care for little ones';

  @override
  String get homePromoBabyBody => 'Child supervision and basic care.';

  @override
  String get homePromoBabyCta => 'Find a babysitter';

  @override
  String get homePromoElderEyebrow => 'Elderly care';

  @override
  String get homePromoElderTitle => 'Company and support';

  @override
  String get homePromoElderBody => 'Non-clinical assistance and companionship.';

  @override
  String get homePromoElderCta => 'Find a helper';

  @override
  String get homeBookAgain => 'Book again';

  @override
  String get timingSceneEmpty => 'Choose a time of day';

  @override
  String get startNotSelectedDays => 'Not in your selected days';

  @override
  String startCountdownTomorrow(String date) {
    return 'Starts tomorrow · $date';
  }

  @override
  String startCountdownDays(int n, String date) {
    return 'Starts in $n days · $date';
  }

  @override
  String get reviewSearching => 'Searching…';

  @override
  String get reviewSearchHint => 'Search to see who matches';

  @override
  String get reviewNoteLabel => 'Note for the worker';

  @override
  String get reviewNoteOptional => '(optional)';

  @override
  String get reviewNoteHint =>
      'e.g. Pets at home, please bring your own gloves';

  @override
  String get reviewReassure =>
      'You will see exact prices before you book. Nothing is charged now.';

  @override
  String get budgetTypicalBand => 'Typical range';

  @override
  String get locationAreaCaption => 'Area';

  @override
  String resultsMatchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workers match your requirement',
      one: '1 worker matches your requirement',
    );
    return '$_temp0';
  }

  @override
  String get resultsNotFiltered =>
      'An hourly budget does not narrow these results. Confirm the rate with the worker.';

  @override
  String get resultsNightNotFiltered =>
      'Night hours do not narrow these results. Confirm them with the worker.';

  @override
  String get resultsSortRating => 'Rating';

  @override
  String get resultsSortExperience => 'Experience';

  @override
  String get resultsSortLabel => 'Sort workers';

  @override
  String get resultsViewProfile => 'View profile';

  @override
  String get resultsInterview => 'Interview';

  @override
  String resultsAreasNear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Areas near you',
      one: 'Area near you',
    );
    return '$_temp0';
  }

  @override
  String get resultsNotFit => 'Not the right fit?';

  @override
  String get resultsChangeRequirement => 'Change your requirement';

  @override
  String resultsShortlistCount(int count) {
    return 'Shortlist, $count saved';
  }

  @override
  String workerFitRating(String rating) {
    return '$rating rated';
  }

  @override
  String get filterShowAll => 'Show all workers';

  @override
  String get filterShowResults => 'Show workers';

  @override
  String filterShowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count workers',
      one: 'Show 1 worker',
      zero: 'No workers match',
    );
    return '$_temp0';
  }

  @override
  String reviewsBreakdownRow(int score, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$score stars: $count reviews',
      one: '$score stars: 1 review',
    );
    return '$_temp0';
  }

  @override
  String get filterAvailabilitySub => 'When the worker is free';

  @override
  String get filterLanguageSub => 'Languages the worker speaks';

  @override
  String get filterExperienceSub => 'Minimum years of work';

  @override
  String get filterRatingSub => 'Minimum customer rating';

  @override
  String get filterSortSub => 'How to order the results';

  @override
  String get filterSortExperienced => 'Most experienced';

  @override
  String get reviewsPrivacy =>
      'Only the reviewer\'s first name is shown. No contact details are ever shared.';

  @override
  String reviewsEmptyBody(String name) {
    return '$name has not been reviewed yet. Reviews appear here after a completed booking.';
  }

  @override
  String get reviewsBackToProfile => 'Back to profile';

  @override
  String get reviewsScrollMore => 'Scroll to load more reviews';

  @override
  String get reviewsAllLoaded => 'You\'ve seen all reviews';

  @override
  String get interviewsAll => 'All';

  @override
  String get interviewsUpcoming => 'Upcoming';

  @override
  String get interviewsPast => 'Past';

  @override
  String get interviewsAllTitle => 'All interviews';

  @override
  String get interviewNext => 'Next interview';

  @override
  String interviewNextSemantics(String name) {
    return 'Next interview with $name, open details';
  }

  @override
  String interviewCdDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String interviewCdHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return '$_temp0';
  }

  @override
  String interviewCdMins(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'mins',
      one: 'min',
    );
    return '$_temp0';
  }

  @override
  String interviewHeadWaiting(String name) {
    return 'Waiting for $name';
  }

  @override
  String get interviewHeadBooked => 'Interview booked';

  @override
  String get interviewHeadDone => 'How did it go?';

  @override
  String get interviewHeadCancelled => 'Interview cancelled';

  @override
  String get interviewPbDone => 'Done';

  @override
  String get interviewPbDecision => 'Decision';

  @override
  String get interviewTlWaiting => 'Waiting for the worker';

  @override
  String get interviewTlAfter => 'After the meeting';

  @override
  String get interviewTlDecisionHint => 'Confirm or look for someone else';

  @override
  String get interviewAddCalendar => 'Add to calendar';

  @override
  String interviewCalendarTitle(String name) {
    return 'Interview with $name';
  }

  @override
  String get interviewCalendarFailed => 'Couldn\'t open your calendar.';

  @override
  String get interviewCancelYes => 'Yes, cancel';

  @override
  String get interviewDateToday => 'Today';

  @override
  String interviewDateHorizon(int days) {
    return 'Choose from $days days including today. Times are in India time (IST).';
  }

  @override
  String interviewTimeLength(int minutes) {
    return '$minutes min visit';
  }

  @override
  String get interviewNoteTitle => 'Add a note';

  @override
  String get interviewNowPickTime => 'Now pick a time';

  @override
  String get interviewReadyToSend => 'Ready to send';

  @override
  String get interviewSentTitle => 'Request sent';

  @override
  String interviewSentBody(String name, String kind, String when) {
    return 'Your $kind request for $when was sent to $name. The time is pending their reply.';
  }

  @override
  String get interviewViewRequest => 'View request';

  @override
  String get interviewTkWorker => 'Worker';

  @override
  String get interviewTkStatus => 'Status';

  @override
  String get interviewTkWaiting => 'Waiting for reply';

  @override
  String get interviewsTabEmpty => 'Nothing here yet';

  @override
  String ratingHow(String name) {
    return 'How was $name?';
  }

  @override
  String get ratingWord1 => 'Poor';

  @override
  String get ratingWord2 => 'Fair';

  @override
  String get ratingWord3 => 'Good';

  @override
  String get ratingWord4 => 'Very good';

  @override
  String get ratingWord5 => 'Excellent';

  @override
  String get historyNotRated => 'Not rated yet';

  @override
  String get historyYouRated => 'You rated';

  @override
  String get repInfo =>
      'Tell us what went wrong. Our team reviews it and finds you other verified workers. Your current worker stays until you choose.';

  @override
  String get repNotesTitle => 'Notes';

  @override
  String get repRequestCancel => 'Cancel';

  @override
  String get repChooseWorkerTitle => 'Choose a worker';

  @override
  String repBannerReadyFor(String name) {
    return 'Pick one to replace $name.';
  }

  @override
  String get hintOptional => '(optional)';

  @override
  String get hintRequired => '(required)';

  @override
  String get pushDiagTitle => 'Push diagnostics';

  @override
  String get pushDiagEntry => 'Push diagnostics (dev)';

  @override
  String get pushDiagSend => 'Send test push';

  @override
  String get pushDiagRunAgain => 'Run again';

  @override
  String get pushDiagRunning => 'Running…';

  @override
  String get pushDiagCopyReport => 'Copy full report';

  @override
  String get pushDiagCopyToken => 'Copy token';

  @override
  String get pushDiagCopied => 'Copied';

  @override
  String get pushDiagOpenSettings => 'Open app settings';

  @override
  String get pushDiagIdle =>
      'Tap “Send test push” to check every step from this device to FCM and back.';

  @override
  String get pushDiagOk => 'FCM working end to end';

  @override
  String pushDiagFailedAt(String step, String source) {
    return 'Failed at: $step [$source]';
  }

  @override
  String get pushDiagSrcFlutter => 'FLUTTER/DEVICE';

  @override
  String get pushDiagSrcNetwork => 'NETWORK';

  @override
  String get pushDiagSrcBackend => 'BACKEND';

  @override
  String get pushDiagSrcFcm => 'FCM';

  @override
  String get pushDiagPass => 'PASS';

  @override
  String get pushDiagFail => 'FAIL';

  @override
  String get pushDiagSkipped => 'SKIPPED';

  @override
  String get pushDiagStepFirebase => 'Firebase';

  @override
  String get pushDiagStepPermission => 'Notification permission';

  @override
  String get pushDiagStepChannel => 'Notification channel';

  @override
  String get pushDiagStepToken => 'FCM token';

  @override
  String get pushDiagStepRegister => 'Backend registration';

  @override
  String get pushDiagStepTrigger => 'Trigger test push';

  @override
  String get pushDiagStepDelivery => 'Delivery';

  @override
  String get pushDiagStepAck => 'Ack';

  @override
  String get wcReasonsError => 'We couldn\'t load the reasons.';

  @override
  String get wcReasonsEmpty =>
      'No reasons are available right now. Please try again later.';

  @override
  String get wcDescTitle => 'Describe what happened';

  @override
  String get wcDescHint => 'What happened?';

  @override
  String get wcErrReasonDisabled =>
      'That reason is no longer available. Please choose another.';

  @override
  String get wcErrNotEligible =>
      'A replacement isn\'t available for this booking right now.';

  @override
  String get wcErrKeyReused =>
      'This request changed since it was first sent. Please review it and send it again.';

  @override
  String get wcErrInProgress =>
      'Your request is still being processed. Please wait a moment.';

  @override
  String get wcErrUncertain =>
      'We couldn\'t confirm whether your request went through. We\'re checking its latest status, so please don\'t send it again yet.';

  @override
  String get wcFindTitle => 'Find another worker';

  @override
  String get wcFindBody =>
      'Tell us why this worker wasn\'t the right fit. This booking will be closed and a new request opened for our team to match a different worker.';

  @override
  String get wcFindPrivacy =>
      'Your reason and notes are for our team only. The previous worker won\'t see them.';

  @override
  String get wcFindSubmit => 'Find another worker';

  @override
  String get wcFindDoneTitle => 'New request created';

  @override
  String get wcFindDoneBody =>
      'Your earlier booking is closed and its history is kept. Our team will match a new worker.';

  @override
  String get wcFindOpenNew => 'Open new request';

  @override
  String get wcPreServiceTitle => 'Changing the worker before service starts';

  @override
  String get wcPreServiceBody =>
      'A replacement can be requested once the service is active. Until then you can cancel this booking, or find another worker after the interview or trial.';

  @override
  String get addressCustomLabelName => 'Custom label';

  @override
  String get stateLabel => 'State';

  @override
  String get stateHint => 'Enter your state';

  @override
  String get coverageNoticeBody =>
      'Our services are currently available in Hyderabad. You can still explore the app as we expand to more cities.';

  @override
  String get coverageNoticeOk => 'Got it';

  @override
  String get homeCityServiceabilityNotice =>
      'You can explore all our services here. Bookings are currently available only in Hyderabad. We plan to expand to more cities.';

  @override
  String get profilePhotoMaxSizeHint => 'Maximum image size: 5 MB';

  @override
  String get profilePhotoTooBig => 'Image size must not exceed 5 MB.';

  @override
  String get profilePhotoCameraOption => 'Take photo';

  @override
  String get profilePhotoGalleryOption => 'Choose from gallery';

  @override
  String get profilePhotoDeleteOption => 'Delete photo';

  @override
  String get profilePhotoDeleteConfirmTitle => 'Delete photo?';

  @override
  String get profilePhotoDeleteConfirmBody =>
      'Your profile photo will be removed and replaced with your initials.';

  @override
  String get profilePhotoDeleteConfirmBtn => 'Delete';

  @override
  String get profilePhotoDeleteUnavailable =>
      'Photo deletion isn\'t available right now. Your photo is unchanged.';

  @override
  String get profilePhotoDeleted => 'Photo removed';

  @override
  String get profilePhotoDeleteUnsupported =>
      'Deleting a saved photo isn\'t supported by the server yet. You can replace it with another photo.';

  @override
  String get addressErrCityEmpty => 'Please enter your city to continue.';

  @override
  String get addressErrAreaEmpty => 'Please enter your area to continue.';

  @override
  String get addressErrHouseEmpty =>
      'Please enter your house / flat number to continue.';

  @override
  String get addressErrStreetEmpty =>
      'Please enter your building or street to continue.';

  @override
  String get addressErrPincodeEmpty => 'Please enter your pincode to continue.';

  @override
  String get addressErrNetwork =>
      'Unable to connect. Please check your internet connection and try again.';

  @override
  String get addressErrGeneric => 'Something went wrong. Please try again.';

  @override
  String get addressErrCheckFields =>
      'Please check the highlighted address fields and try again.';

  @override
  String get profilePhotoCropTitle => 'Adjust photo';

  @override
  String get profilePhotoCropHint =>
      'Drag to reposition and pinch or use the slider to zoom';

  @override
  String get profilePhotoCropConfirm => 'Use photo';

  @override
  String get profilePhotoCropCancel => 'Cancel';

  @override
  String get profilePhotoCropZoomIn => 'Zoom in';

  @override
  String get profilePhotoCropZoomOut => 'Zoom out';

  @override
  String get profilePhotoCropFailed =>
      'We couldn\'t prepare this photo. Please choose another JPG or PNG.';
}
