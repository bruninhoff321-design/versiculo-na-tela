import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/audio/narration_service.dart';
import 'data/conteudo/content_updates.dart';
import 'data/local/app_local_store.dart';
import 'data/notifications/notification_service.dart';
import 'data/repositories/theme_taxonomy_repository_impl.dart';
import 'data/repositories/verse_repository_impl.dart';
import 'data/widget_bridge/widget_sync_service.dart';
import 'presentation/state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.versiculonatela.app.prayer_audio',
    androidNotificationChannelName: 'Áudio da oração',
    androidNotificationOngoing: true,
  );

  final localStore = AppLocalStore();
  await localStore.init();
  NarrationService.instance.voice.value = localStore.readVoice();

  final appState = AppState(
    verseRepository: AssetVerseRepository(),
    taxonomyRepository: AssetThemeTaxonomyRepository(),
    localStore: localStore,
    widgetSync: WidgetSyncService(),
    updates: ContentUpdates(),
    notifications: NotificationService(),
  );
  // bootstrap() é assíncrono; a UI mostra um loading (ver app.dart) até
  // terminar, então não precisamos aguardar aqui antes do runApp.
  unawaited(appState.bootstrap());

  runApp(
    ChangeNotifierProvider.value(
      value: appState,
      child: const VersiculoNaTelaApp(),
    ),
  );
}
