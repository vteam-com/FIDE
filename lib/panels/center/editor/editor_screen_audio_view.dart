import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/audio_clip.dart';
import 'package:fide/models/audio_edit.dart';
import 'package:fide/models/clock_time.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/audio_edit_controller.dart';
import 'package:fide/services/audio_file_service.dart';
import 'package:fide/services/audio_playback.dart';
import 'package:fide/widgets/audio_waveform.dart';
import 'package:fide/widgets/compact_slider.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/file_facts_label.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:fide/widgets/viewer_toolbar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Edits a sound file without leaving FIDE: plays and stops it, trims it
/// by dragging the handles on its waveform, changes its speed without
/// changing its pitch and its pitch without changing its speed; the
/// editor's Save writes it over the file in the file's own format.
///
/// Play plays the sound as edited, the playhead following on the
/// original's waveform.
class EditorScreenAudioView extends ConsumerStatefulWidget {
  /// Creates the audio editor of [filePath].
  const EditorScreenAudioView({
    super.key,
    required this.filePath,
    required this.onSaveChanged,
  });

  /// The sound edited.
  final String filePath;

  /// Called with what writes the edited sound over the file while there
  /// are changes to save, and with null once there are none; the editor's
  /// Save runs it, so the sound saves as every file does.
  final ValueChanged<AsyncCallback?> onSaveChanged;

  @override
  ConsumerState<EditorScreenAudioView> createState() =>
      _EditorScreenAudioViewState();
}

class _EditorScreenAudioViewState extends ConsumerState<EditorScreenAudioView>
    with SingleTickerProviderStateMixin {
  /// Hertz in a kilohertz.
  static const int _hertzPerKilohertz = 1000;

  /// Ways the pitch shifts: down and up.
  static const int _directions = 2;

  /// Channels of a stereo sound.
  static const int _stereoChannels = 2;

  /// The work on the sound: loading, editing, playing and saving it.
  late final AudioEditController _controller;

  /// The save last reported to [EditorScreenAudioView.onSaveChanged].
  AsyncCallback? _reportedSave;

  @override
  void initState() {
    super.initState();
    _controller = AudioEditController(
      files: ref.read(audioFileServiceProvider),
      playback: AudioPlayback(
        ref.read(desktopShellProvider),
        ref.read(audioFileServiceProvider),
      ),
      vsync: this,
    );
    unawaited(_controller.load(widget.filePath));
  }

  @override
  void didUpdateWidget(EditorScreenAudioView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath) {
      unawaited(_controller.load(widget.filePath));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (_ /*context*/, _) {
      _reportSave(_controller.canSave ? _controller.save : null);
      if (_controller.error case final error?) {
        return EmptyState.error(
          title: EditorStrings.cantOpenThisSound,
          message: ReadableError.describe(error),
        );
      }
      final audio = _controller.audio;
      if (audio == null) return const LoadingPlaceholder();
      return Column(
        children: [
          _buildToolbar(audio),
          Expanded(child: _buildWaveform(audio)),
          _buildFooter(audio.clip),
        ],
      );
    },
  );

  /// Play, the length as edited, then the file's facts.
  Widget _buildToolbar(LoadedAudio audio) {
    final clip = audio.clip;
    final playing = _controller.isPlaying;
    return ViewerToolbar(
      leading: [
        // Its ring spins while the sound is made to play, or saved
        TaskButton(
          key: const Key('keyAudioPlay'),
          icon: AppIcon.play,
          tooltip: EditorStrings.play,
          stopTooltip: AppStrings.stop,
          running: playing || _controller.isBusy,
          live: _controller.isLive,
          onRun: _togglePlay,
          onStop: playing ? _controller.stop : null,
        ),
        Text(
          _controller.edit.lengthOf(clip.duration).clockLabel,
          style: AppTextStyle.monospace,
        ),
      ],
      trailing: [
        FileFactsLabel(
          key: ObjectKey(audio),
          filePath: widget.filePath,
          facts: [_sampleRateLabel(clip), _channelsLabel(clip)],
        ),
      ],
    );
  }

  /// The original's waveform, its handles trimming the sound, the
  /// playhead on it while it plays.
  Widget _buildWaveform(LoadedAudio audio) {
    final edit = _controller.edit;
    return Padding(
      padding: AppPadding.panelContent,
      child: AudioWaveform(
        peaks: audio.peaks,
        start: edit.start,
        end: edit.end,
        playhead: _controller.playhead,
        onTrimmed: (start, end) =>
            _controller.change(edit.copyWith(start: start, end: end)),
      ),
    );
  }

  /// The trim, speed and pitch of [clip] as edited, and Discard.
  Widget _buildFooter(AudioClip clip) {
    final edit = _controller.edit;
    final canEdit = !_controller.isBusy;
    return HeaderBar(
      isFooter: true,
      child: Wrap(
        spacing: AppSpacing.xLarge,
        runSpacing: AppSpacing.medium,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _buildLabel(
            EditorStrings.trim,
            '${(clip.duration * edit.start).clockLabel}'
            ' – ${(clip.duration * edit.end).clockLabel}',
          ),
          _buildLabel(
            EditorStrings.speed,
            (edit.tempo * AppMetric.percent).percent,
            CompactSlider(
              value: edit.tempo * AppMetric.percent,
              min: EditorConfig.audioMinTempoPercent.toDouble(),
              max: EditorConfig.audioMaxTempoPercent.toDouble(),
              divisions:
                  (EditorConfig.audioMaxTempoPercent -
                      EditorConfig.audioMinTempoPercent) ~/
                  EditorConfig.audioTempoStepPercent,
              onChanged: canEdit
                  ? (percent) => _controller.change(
                      edit.copyWith(tempo: percent.round() / AppMetric.percent),
                    )
                  : null,
            ),
          ),
          _buildLabel(
            EditorStrings.pitch,
            EditorStrings.semitones(
              '${edit.semitones > 0 ? '+' : ''}${edit.semitones}',
            ),
            CompactSlider(
              value: edit.semitones.toDouble(),
              min: -EditorConfig.audioMaxSemitones.toDouble(),
              max: EditorConfig.audioMaxSemitones.toDouble(),
              // One step per semitone, down and up
              divisions: EditorConfig.audioMaxSemitones * _directions,
              onChanged: canEdit
                  ? (semitones) => _controller.change(
                      edit.copyWith(semitones: semitones.round()),
                    )
                  : null,
            ),
          ),
          CompactTextButton(
            icon: AppIcon.discard,
            label: AppStrings.discard,
            tooltip: AppStrings.discardChanges,
            onPressed: canEdit && !edit.isNone
                ? () => _controller.change(AudioEdit.none)
                : null,
          ),
        ],
      ),
    );
  }

  /// A footer control: [title], then [control] when given, then its
  /// [value].
  Widget _buildLabel(String title, String value, [Widget? control]) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.medium,
      children: [
        Text(title, style: AppTextStyle.secondary(context)),
        ?control,
        Text(value, style: AppTextStyle.monospace),
      ],
    );
  }

  /// "Mono", "Stereo" or the number of channels of [clip].
  static String _channelsLabel(AudioClip clip) =>
      switch (clip.channels.length) {
        1 => EditorStrings.mono,
        _stereoChannels => EditorStrings.stereo,
        final count => count.count(AppStrings.channelNoun),
      };

  /// Reports [save] to [EditorScreenAudioView.onSaveChanged] once this
  /// frame is built, when it changed.
  void _reportSave(AsyncCallback? save) {
    if (save == _reportedSave) return;
    _reportedSave = save;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSaveChanged(save);
    });
  }

  /// "44.1 kHz": [clip]'s sample rate in kilohertz.
  static String _sampleRateLabel(AudioClip clip) {
    final kilohertz = clip.sampleRate / _hertzPerKilohertz;
    final text = kilohertz == kilohertz.roundToDouble()
        ? '${kilohertz.round()}'
        : '$kilohertz';
    return EditorStrings.kilohertz(text);
  }

  /// Plays the edited sound, telling why when it can't.
  Future<void> _togglePlay() async {
    try {
      await _controller.togglePlay();
    } on Exception catch (error) {
      if (mounted) {
        MessageBox.showError(
          context,
          ReadableError.failed(EditorStrings.playTheSound, error),
        );
      }
    }
  }
}
