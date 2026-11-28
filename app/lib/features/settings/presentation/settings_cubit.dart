import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';

class SettingsCubit extends Cubit<(ThemeMode, bool)> {
  SettingsCubit(this.box)
    : super((
        ThemeMode.values.byName(
          box.get('theme', defaultValue: 'system') as String,
        ),
        box.get('compact', defaultValue: false) as bool,
      ));
  final Box<dynamic> box;

  Future<void> theme(ThemeMode value) async {
    await box.put('theme', value.name);
    if (!isClosed) emit((value, state.$2));
  }

  Future<void> compact(bool value) async {
    await box.put('compact', value);
    if (!isClosed) emit((state.$1, value));
  }
}
