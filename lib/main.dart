import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/links/incoming_links.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white, systemNavigationBarColor: Colors.white),
  );
  // A page of the website the app was opened with, or is sent while it runs: held until the signed-in app opens it.
  unawaited(IncomingLinks.instance.start());
  runApp(const IcrApp());
}
