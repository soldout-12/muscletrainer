import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'main.dart' show Trainer;
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  final parent = File(Platform.resolvedExecutable).parent.path;
  final store = LibraryStore(
    factory: databaseFactoryFfi,
    path: '$parent/muscletrainer.db',
  );
  await store.load();
  runApp(Trainer(store));
}
