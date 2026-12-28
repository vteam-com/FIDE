import 'package:fide/models/app_frame.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:flutter/foundation.dart';

/// What the Performance pane shows of the app run: an immutable value,
/// replaced on each change.
@immutable
class PerformanceState {
  /// Creates the state of a pane whose app is run when [isAttached].
  const PerformanceState({
    this.isAttached = false,
    this.countsRebuilds = false,
    this.isRecording = false,
    this.frames = const [],
    this.pickedNumber,
  });

  /// Whether the app tells the widgets it rebuilds, as one debugged does,
  /// but not one profiled.
  final bool countsRebuilds;

  /// The last frames recorded, oldest first.
  final List<AppFrame> frames;

  /// Whether an app is debugged or profiled.
  final bool isAttached;

  /// Whether the frames drawn are being recorded.
  final bool isRecording;

  /// The number of the frame picked; null when none is.
  final int? pickedNumber;

  @override
  int get hashCode => Object.hash(
    isAttached,
    countsRebuilds,
    isRecording,
    Object.hashAll(frames),
    pickedNumber,
  );

  /// The frame picked; null when none is, or it is no longer kept.
  AppFrame? get picked =>
      frames.where((frame) => frame.number == pickedNumber).firstOrNull;

  /// The widgets rebuilt for the frame picked, or for every frame when
  /// none is, the most rebuilt first.
  List<RebuiltWidget> get rebuilt => RebuiltWidget.total([
    for (final frame in picked == null ? frames : [picked!]) frame.rebuilt,
  ]);

  @override
  bool operator ==(Object other) =>
      other is PerformanceState &&
      other.isAttached == isAttached &&
      other.countsRebuilds == countsRebuilds &&
      other.isRecording == isRecording &&
      other.pickedNumber == pickedNumber &&
      listEquals(other.frames, frames);

  /// This state with the values given replacing its own.
  PerformanceState copyWith({bool? isRecording, List<AppFrame>? frames}) =>
      PerformanceState(
        isAttached: isAttached,
        countsRebuilds: countsRebuilds,
        isRecording: isRecording ?? this.isRecording,
        frames: frames ?? this.frames,
        pickedNumber: pickedNumber,
      );

  /// This state with the frame [number] picked, none when null.
  PerformanceState picking(int? number) => PerformanceState(
    isAttached: isAttached,
    countsRebuilds: countsRebuilds,
    isRecording: isRecording,
    frames: frames,
    pickedNumber: number,
  );
}
