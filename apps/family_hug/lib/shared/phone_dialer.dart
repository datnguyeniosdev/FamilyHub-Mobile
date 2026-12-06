import 'package:url_launcher/url_launcher.dart';

/// Calls go through the OS dialer so they still work offline (spec section 08).
abstract interface class PhoneDialer {
  Future<bool> dial(String number);
}

class UrlLauncherDialer implements PhoneDialer {
  const UrlLauncherDialer();
  @override
  Future<bool> dial(String number) =>
      launchUrl(Uri(scheme: 'tel', path: number));
}
