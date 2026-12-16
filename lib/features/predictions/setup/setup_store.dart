import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SetupStep { baseline, rest, tired }

abstract class SetupStore {
  Future<Set<SetupStep>> load(String uid);
  Future<void> markDone(String uid, SetupStep step);
}

/// First-time setup progress, per user. Kept in the user's Firestore profile
/// (so it follows them to another phone) and mirrored locally (so a flaky
/// connection doesn't send them through setup again).
class FirestoreSetupStore implements SetupStore {
  static const _field = 'eogSetupSteps';

  String _key(String uid) => 'eog_setup_steps_$uid';

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  @override
  Future<Set<SetupStep>> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final names = {...?prefs.getStringList(_key(uid))};
    if (names.length < SetupStep.values.length) {
      try {
        final snap = await _doc(uid).get().timeout(const Duration(seconds: 6));
        final remote = snap.data()?[_field];
        if (remote is List) names.addAll(remote.map((e) => e.toString()));
        await prefs.setStringList(_key(uid), names.toList());
      } catch (_) {
        // Offline: the local copy is the best we have.
      }
    }
    return {
      for (final s in SetupStep.values)
        if (names.contains(s.name)) s,
    };
  }

  @override
  Future<void> markDone(String uid, SetupStep step) async {
    final prefs = await SharedPreferences.getInstance();
    final names = {...?prefs.getStringList(_key(uid)), step.name};
    await prefs.setStringList(_key(uid), names.toList());
    try {
      await _doc(uid).set({
        'uid': uid,
        _field: FieldValue.arrayUnion([step.name]),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 6));
    } catch (_) {
      // Saved locally; Firestore's own queue retries the write when online.
    }
  }
}
