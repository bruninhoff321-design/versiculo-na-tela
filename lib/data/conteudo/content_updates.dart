import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Novidades sem trocar de versão: orações, frases e atitudes publicadas
/// depois. O app confere uma vez por dia e guarda para usar sem internet.
class ContentUpdates {
  static const _url =
      'https://github.com/bruninhoff321-design/versiculo-na-tela/releases/download/conteudo/catalogo.json';

  Future<File> _file() async => File(
      '${(await getApplicationSupportDirectory()).path}/catalogo.json');

  Future<Map<String, dynamic>?> saved() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    } catch (error) {
      debugPrint('Novidades ilegíveis: $error');
      return null;
    }
  }

  /// Baixa o catálogo. Nulo se não há internet ou se veio algo inválido.
  Future<Map<String, dynamic>?> fetch() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(Uri.parse(_url));
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;
      final raw = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['formato'] != 1) return null;
      await (await _file()).writeAsString(raw, flush: true);
      return json;
    } catch (error) {
      debugPrint('Não foi possível buscar novidades: $error');
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
