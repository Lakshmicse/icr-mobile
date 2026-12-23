import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/links/incoming_links.dart';
import 'features/shell/nav_web_icons.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white, systemNavigationBarColor: Colors.white),
  );
  // A page of the website the app was opened with, or is sent while it runs: held until the signed-in app opens it.
  unawaited(IncomingLinks.instance.start());
  // The bottom bar's icons, parsed while sign-in shows, so the bar never opens with an empty slot. A failure here only
  // means an icon is parsed when it is first drawn instead.
  NavWebIcon.precache().ignore();
  runApp(const IcrApp());
}
