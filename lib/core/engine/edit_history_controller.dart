import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/edit_config.dart';

class EditHistoryState {
  const EditHistoryState({
    required this.current,
    this.undoStack = const <EditConfig>[],
    this.redoStack = const <EditConfig>[],
  });

  final EditConfig current;
  final List<EditConfig> undoStack;
  final List<EditConfig> redoStack;

  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;
}

/// Non-destructive Undo/Redo history controller storing lightweight [EditConfig] snapshots.
class EditHistoryController extends Notifier<EditHistoryState> {
  static const int maxHistoryEntries = 50;

  @override
  EditHistoryState build() {
    return const EditHistoryState(current: EditConfig());
  }

  void update(EditConfig next) {
    final updatedUndo = [...state.undoStack, state.current];
    final trimmedUndo = updatedUndo.length > maxHistoryEntries
        ? updatedUndo.sublist(updatedUndo.length - maxHistoryEntries)
        : updatedUndo;

    state = EditHistoryState(
      current: next,
      undoStack: trimmedUndo,
      redoStack: const <EditConfig>[],
    );
  }

  void undo() {
    if (!state.canUndo) return;
    final previous = state.undoStack.last;
    state = EditHistoryState(
      current: previous,
      undoStack: state.undoStack.sublist(0, state.undoStack.length - 1),
      redoStack: [...state.redoStack, state.current],
    );
  }

  void redo() {
    if (!state.canRedo) return;
    final next = state.redoStack.last;
    state = EditHistoryState(
      current: next,
      undoStack: [...state.undoStack, state.current],
      redoStack: state.redoStack.sublist(0, state.redoStack.length - 1),
    );
  }

  void reset() {
    update(const EditConfig());
  }
}

final editHistoryProvider =
    NotifierProvider<EditHistoryController, EditHistoryState>(
  EditHistoryController.new,
);
