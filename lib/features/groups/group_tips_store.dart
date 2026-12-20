import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'data/group_models.dart';

/// What the phone remembers about groups for one member (decision 39, §2.2.4): the setup tips and the welcome card
/// they closed, the welcome note they received, and whether a group's note was ever looked for on this device.
abstract class GroupTipsStore {
  Future<GroupTips> load();
  Future<void> save(GroupTips tips);
}

/// Every group's remembered state, by slug (JSON).
class GroupTips {
  const GroupTips({this.bySlug = const {}});

  final Map<String, GroupTipState> bySlug;

  /// One group's state (empty when none is kept).
  GroupTipState of(String slug) => bySlug[slug] ?? const GroupTipState();

  /// These tips with [slug]'s state replaced.
  GroupTips withState(String slug, GroupTipState state) => GroupTips(bySlug: {...bySlug, slug: state});

  Map<String, Object> toJson() => {for (final e in bySlug.entries) e.key: e.value.toJson()};

  /// What [json] holds; anything unreadable is left out (a store that cannot be read is empty, never an error).
  static GroupTips fromJson(Object? json) {
    if (json is! Map) return const GroupTips();
    return GroupTips(
      bySlug: {
        for (final e in json.entries)
          if (e.key is String && e.value is Map) e.key as String: GroupTipState.fromJson(e.value as Map),
      },
    );
  }
}

/// One group's remembered state: the tip ids closed (the setup tips' and `welcome`, the welcome card), the welcome
/// note received, and whether the note was looked for (once per group on this device, found or not).
class GroupTipState {
  const GroupTipState({this.dismissed = const {}, this.welcome, this.welcomeChecked = false});

  final Set<String> dismissed;
  final GroupWelcome? welcome;
  final bool welcomeChecked;

  GroupTipState copyWith({Set<String>? dismissed, GroupWelcome? welcome, bool? welcomeChecked}) => GroupTipState(
    dismissed: dismissed ?? this.dismissed,
    welcome: welcome ?? this.welcome,
    welcomeChecked: welcomeChecked ?? this.welcomeChecked,
  );

  Map<String, Object> toJson() => {
    'dismissed': [...dismissed],
    'welcome': ?welcome?.toJson(),
    'welcomeChecked': welcomeChecked,
  };

  static GroupTipState fromJson(Map json) => GroupTipState(
    dismissed: {
      for (final d in json['dismissed'] is List ? json['dismissed'] as List : const [])
        if (d is String) d,
    },
    welcome: GroupWelcome.fromJson(json['welcome']),
    welcomeChecked: json['welcomeChecked'] == true,
  );
}

/// On the device, per member (key `icr.groups.v1.<userId>`, flutter_secure_storage, as `SecureRecentStore`): a store
/// that cannot be read or written is empty and quiet, never an error.
class SecureGroupTipsStore implements GroupTipsStore {
  SecureGroupTipsStore({required this.userId, FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final String userId;
  final FlutterSecureStorage _storage;

  String get _key => 'icr.groups.v1.$userId';

  @override
  Future<GroupTips> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return const GroupTips();
      return GroupTips.fromJson(jsonDecode(raw));
    } catch (_) {
      return const GroupTips();
    }
  }

  @override
  Future<void> save(GroupTips tips) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(tips.toJson()));
    } catch (_) {}
  }
}

/// Kept in memory only: tests and the demo.
class MemoryGroupTipsStore implements GroupTipsStore {
  MemoryGroupTipsStore([GroupTips? initial]) : _tips = initial ?? const GroupTips();

  GroupTips _tips;

  /// What was saved last (for a test).
  GroupTips get saved => _tips;

  @override
  Future<GroupTips> load() async => _tips;

  @override
  Future<void> save(GroupTips tips) async => _tips = tips;
}
