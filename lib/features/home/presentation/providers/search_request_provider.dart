import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cada incremento pide enfocar el buscador del Inicio (botón «Buscar» de
/// la barra inferior).
class SearchRequest extends Notifier<int> {
  @override
  int build() => 0;

  void request() => state++;
}

final searchRequestProvider = NotifierProvider<SearchRequest, int>(
  SearchRequest.new,
);
