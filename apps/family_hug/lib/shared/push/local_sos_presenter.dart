import 'package:native_services/native_services.dart';

export 'package:native_services/native_services.dart' show LocalSosPresenter;

/// Where a tap on an SOS notification leads. A helper is not in the family, so they get their own screen;
/// family members open the existing incoming-SOS screen (the activity event id of a request is `sos:<request id>`).
String routeForSosTap(SosNotificationTap tap) => tap.helper ? '/helper/request/${tap.requestId}' : '/sos/incoming/sos:${tap.requestId}';
