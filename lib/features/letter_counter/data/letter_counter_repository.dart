import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/preferences_store.dart';
import '../domain/letter_counter.dart';

/// Borrador y opciones del contador en preferencias (SPEC §9).
class LetterCounterRepository {
  LetterCounterRepository(this._prefs);

  final PreferencesStore _prefs;

  static const _textKey = 'letter_counter.text';
  static const _optionsKey = 'letter_counter.options';
  static const _sortKey = 'letter_counter.sort';

  Future<String> loadText() async => await _prefs.getString(_textKey) ?? '';

  Future<void> saveText(String text) => _prefs.setString(_textKey, text);

  Future<LetterCountOptions> loadOptions() async {
    final raw = await _prefs.getString(_optionsKey);
    if (raw == null) return const LetterCountOptions();
    try {
      return LetterCountOptions.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const LetterCountOptions(); // opciones dañadas: valores base
    }
  }

  Future<void> saveOptions(LetterCountOptions options) =>
      _prefs.setString(_optionsKey, jsonEncode(options.toJson()));

  Future<LetterSort> loadSort() async {
    final raw = await _prefs.getString(_sortKey);
    return LetterSort.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => LetterSort.alphabetical,
    );
  }

  Future<void> saveSort(LetterSort sort) =>
      _prefs.setString(_sortKey, sort.name);
}

final letterCounterRepositoryProvider = Provider<LetterCounterRepository>(
  (ref) => LetterCounterRepository(ref.watch(preferencesStoreProvider)),
);
