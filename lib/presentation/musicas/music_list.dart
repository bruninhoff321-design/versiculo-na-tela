import 'package:flutter/material.dart';

import '../../data/audio/music_service.dart';

/// Lista das músicas instrumentais do app, com tocar/pausar.
class MusicList extends StatelessWidget {
  const MusicList({super.key});

  @override
  Widget build(BuildContext context) {
    final gold = Theme.of(context).colorScheme.primary;
    return ValueListenableBuilder<String?>(
      valueListenable: MusicService.instance.current,
      builder: (context, current, _) => Column(
        children: [
          for (final track in kMusicTracks)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: gold.withOpacity(current == track.id ? .3 : .12),
                child: Icon(
                  current == track.id
                      ? Icons.graphic_eq_rounded
                      : Icons.music_note_rounded,
                  color: gold,
                ),
              ),
              title: Text(track.title,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(track.description),
              trailing: Icon(current == track.id
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_outline_rounded,
                  size: 32),
              onTap: () => MusicService.instance.toggle(track.id),
            ),
        ],
      ),
    );
  }
}
