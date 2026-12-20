/// A class into the learner's own calendar, as the website offers it (`lib/ics.ts`, `ClassCalendarMenu.tsx`,
/// `components/calendar/EventRow.tsx`): no sign-in and nothing stored. Google and Outlook take a prefilled "new
/// event" link, and anything else takes an `.ics` file, saved through the phone's "Save as".
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

/// One calendar entry.
class ClassCalendarEntry {
  const ClassCalendarEntry({
    required this.uid,
    required this.start,
    required this.end,
    required this.title,
    this.description,
    this.location,
    this.url,
  });

  final String uid;
  final DateTime start;
  final DateTime end;
  final String title;
  final String? description;
  final String? location;
  final String? url;
}

/// `20261108T123000Z`: every stamp is UTC.
String icsStamp(DateTime d) {
  final u = d.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${u.year.toString().padLeft(4, '0')}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
}

/// RFC 5545 text: backslash, comma and semicolon escaped, newlines as `\n`.
String icsEscape(String v) =>
    v.replaceAll(r'\', r'\\').replaceAllMapped(RegExp('[,;]'), (m) => '\\${m[0]}').replaceAll(RegExp(r'\r?\n'), r'\n');

/// Google Calendar's "create event" template (`googleCalendarUrl`).
Uri googleCalendarUri(ClassCalendarEntry e) => Uri.https('calendar.google.com', '/calendar/render', {
  'action': 'TEMPLATE',
  'text': e.title,
  'dates': '${icsStamp(e.start)}/${icsStamp(e.end)}',
  if (e.description != null && e.description!.isNotEmpty) 'details': e.description!,
  if (e.location != null && e.location!.isNotEmpty) 'location': e.location!,
});

/// Which Outlook: Microsoft 365 (and so Teams) or Outlook.com.
enum OutlookAccount { work, personal }

/// Outlook's compose deep link (`outlookCalendarUrl`): the same path on two hosts.
Uri outlookCalendarUri(ClassCalendarEntry e, OutlookAccount account) => Uri.https(
  account == OutlookAccount.work ? 'outlook.office.com' : 'outlook.live.com',
  '/calendar/0/deeplink/compose',
  {
    'path': '/calendar/action/compose',
    'rru': 'addevent',
    'subject': e.title,
    'startdt': e.start.toUtc().toIso8601String(),
    'enddt': e.end.toUtc().toIso8601String(),
    if (e.description != null && e.description!.isNotEmpty) 'body': e.description!,
    if (e.location != null && e.location!.isNotEmpty) 'location': e.location!,
  },
);

/// One entry as a calendar file (`buildIcs`), lines joined by CRLF. [prodId] names the module it came from.
String classIcs(ClassCalendarEntry e, {String prodId = '-//ICR//Learning//EN', DateTime? stamp}) {
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:$prodId',
    'BEGIN:VEVENT',
    'UID:${e.uid}',
    'DTSTAMP:${icsStamp(stamp ?? DateTime.now())}',
    'DTSTART:${icsStamp(e.start)}',
    'DTEND:${icsStamp(e.end)}',
    'SUMMARY:${icsEscape(e.title)}',
    if (e.description != null && e.description!.isNotEmpty) 'DESCRIPTION:${icsEscape(e.description!)}',
    if (e.location != null && e.location!.isNotEmpty) 'LOCATION:${icsEscape(e.location!)}',
    if (e.url != null && e.url!.isNotEmpty) 'URL:${e.url}',
    'END:VEVENT',
    'END:VCALENDAR',
  ];
  return lines.join('\r\n');
}

/// The file name a class's `.ics` is saved as (`icr-class-<id>.ics`, letters and digits of the id only).
String classIcsName(String id) => 'icr-class-${id.replaceAll(RegExp('[^a-zA-Z0-9]'), '')}.ics';

/// Where a calendar choice goes: the phone's apps, or a recorder in tests.
abstract class ClassCalendarDevice {
  const ClassCalendarDevice();

  /// Opens a calendar's web page (Google, Outlook) outside the app. False when nothing could open it.
  Future<bool> open(Uri uri);

  /// Offers [text] as [fileName] through the phone's "Save as". False when the member backed out.
  Future<bool> saveIcs(String fileName, String text);
}

/// The phone itself.
class SystemClassCalendarDevice extends ClassCalendarDevice {
  const SystemClassCalendarDevice();

  @override
  Future<bool> open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Future<bool> saveIcs(String fileName, String text) async {
    final saved = await FilePicker.saveFile(
      fileName: fileName,
      bytes: utf8.encode(text),
      mimeType: 'text/calendar',
      dialogTitle: 'Save $fileName',
    );
    return saved != null;
  }
}
