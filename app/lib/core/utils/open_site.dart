import 'package:ticklo/core/config/env.dart';
import 'package:url_launcher/url_launcher.dart';

/// D-134: opens a page of the TickLO website inside the app (Custom Tab on
/// Android, Safari view on iOS). Never the external browser: links to the website
/// open the app now, so an external launch would come straight back into the app.
/// `in_app=1` tells the website not to show its "Open in the app" bar there.
Future<bool> openSite(String path) => openSiteUri(Env.site(path));

Future<bool> openSiteUri(Uri uri) => launchUrl(
  uri.replace(queryParameters: {...uri.queryParameters, 'in_app': '1'}),
  mode: LaunchMode.inAppBrowserView,
).catchError((Object _) => false);
