import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Identificador único local (UUID v4).
String newId() => _uuid.v4();
