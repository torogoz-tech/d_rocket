import 'dart:async';

import 'form_step.dart';
import 'form_wizard_status.dart';

/// Coordinates validation and navigation across independent form steps.
///
/// The wizard owns navigation state only. Each [FormStep] keeps its own model,
/// fields and validation rules, so the API remains usable with any UI layer or
/// with no UI at all.
class FormWizard {
  FormWizard({required List<FormStep<dynamic>> steps})
      : _steps = List<FormStep<dynamic>>.unmodifiable(steps) {
    if (_steps.isEmpty) {
      throw ArgumentError.value(steps, 'steps', 'must not be empty');
    }
    final Set<String> ids = <String>{};
    for (final FormStep<Object?> step in _steps) {
      if (step.id.isEmpty || !ids.add(step.id)) {
        throw ArgumentError.value(
          step.id,
          'steps',
          'step ids must be non-empty and unique',
        );
      }
    }
    _status = FormWizardStatus.active;
  }

  final List<FormStep<dynamic>> _steps;
  final StreamController<FormWizardStatus> _statusController =
      StreamController<FormWizardStatus>.broadcast(sync: true);
  int _index = 0;
  late FormWizardStatus _status;
  bool _disposed = false;

  List<FormStep<dynamic>> get steps => _steps;
  int get currentIndex => _index;
  FormStep<dynamic> get currentStep => _steps[_index];
  FormWizardStatus get status => _status;
  bool get isFirst => _index == 0;
  bool get isLast => _index == _steps.length - 1;
  Stream<FormWizardStatus> get statuses => _statusController.stream;

  /// Validates the current step and advances when it is valid.
  Future<bool> next() async {
    _ensureActive();
    _setStatus(FormWizardStatus.validating);
    if (!await currentStep.form.validateAsync()) {
      _setStatus(FormWizardStatus.failed);
      return false;
    }
    if (isLast) {
      _setStatus(FormWizardStatus.completed);
      return true;
    }
    _index++;
    _setStatus(FormWizardStatus.active);
    return true;
  }

  /// Moves to the previous step without revalidating or discarding values.
  void previous() {
    _ensureActive();
    if (!isFirst) _index--;
    _setStatus(FormWizardStatus.active);
  }

  /// Validates all steps in order and completes only when every step is valid.
  Future<bool> validateAll() async {
    _ensureActive();
    _setStatus(FormWizardStatus.validating);
    for (final FormStep<dynamic> step in _steps) {
      if (!await step.form.validateAsync()) {
        _index = _steps.indexOf(step);
        _setStatus(FormWizardStatus.failed);
        return false;
      }
    }
    _setStatus(FormWizardStatus.completed);
    return true;
  }

  /// Disposes the coordinator without disposing caller-owned forms.
  Future<void> dispose() async {
    if (_disposed) return;
    _setStatus(FormWizardStatus.disposed);
    _disposed = true;
    await _statusController.close();
  }

  void _setStatus(FormWizardStatus next) {
    _status = next;
    if (!_disposed && !_statusController.isClosed) _statusController.add(next);
  }

  void _ensureActive() {
    if (_disposed) throw StateError('FormWizard has been disposed.');
  }
}
