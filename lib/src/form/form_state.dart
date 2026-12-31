import 'dart:async';

import 'form_error.dart';
import 'form_field_state.dart';
import 'form_validation_mode.dart';
import 'form_validation_state.dart';
import 'form_validation_result.dart';
import 'form_validator.dart';
import 'form_submit_state.dart';
import 'form_state_snapshot.dart';
import 'form_field_snapshot.dart';
import '../rest/error.dart';
import '../rest/rest_problem_details.dart';

/// Coordinates generated field states and safely constructs a model.
class FormState<T> {
  /// Creates a form state around registered fields and a model constructor.
  FormState({
    required Map<String, FormFieldState<Object?>> fields,
    required T Function() builder,
    List<FormValidator<T>>? validators,
    List<AsyncFormValidator<T>>? asyncValidators,
    this.asyncValidationDebounce,
    this.validationMode = FormValidationMode.onSubmit,
  })  : _fields = Map<String, FormFieldState<Object?>>.unmodifiable(fields),
        _builder = builder,
        _validators = List<FormValidator<T>>.unmodifiable(
          validators ?? <FormValidator<T>>[],
        ),
        _asyncValidators = List<AsyncFormValidator<T>>.unmodifiable(
          asyncValidators ?? <AsyncFormValidator<T>>[],
        ) {
    for (final FormFieldState<Object?> field in _fields.values) {
      field.validationMode = validationMode;
    }
  }

  final Map<String, FormFieldState<Object?>> _fields;
  final T Function() _builder;
  final List<FormValidator<T>> _validators;
  final List<AsyncFormValidator<T>> _asyncValidators;
  final List<FormError> _formErrors = <FormError>[];
  final StreamController<FormValidationState> _validationStateController =
      StreamController<FormValidationState>.broadcast(sync: true);
  final StreamController<FormSubmitState> _submitStateController =
      StreamController<FormSubmitState>.broadcast(sync: true);
  FormValidationState _validationState = FormValidationState.idle;
  FormSubmitState _submitState = FormSubmitState.idle;
  Object? _submitError;
  int _validationGeneration = 0;

  /// Controls automatic validation for registered fields.
  final FormValidationMode validationMode;

  /// Waits before invoking form-level asynchronous validators.
  final Duration? asyncValidationDebounce;

  /// Registered generated fields by model field name.
  Map<String, FormFieldState<Object?>> get fields => _fields;

  /// Current validation result without triggering another validation pass.
  FormValidationResult get validation => _buildValidationResult();

  /// Whether all fields are currently valid.
  bool get isValid => validation.isValid;

  /// Current synchronous/asynchronous validation state.
  FormValidationState get validationState => _validationState;

  /// Emits whenever [validationState] changes.
  Stream<FormValidationState> get validationStates =>
      _validationStateController.stream;

  /// Current submission lifecycle state.
  FormSubmitState get submitState => _submitState;

  /// Error captured by the last failed submission, if any.
  Object? get submitError => _submitError;

  /// Emits whenever [submitState] changes.
  Stream<FormSubmitState> get submitStates => _submitStateController.stream;

  /// All current field errors.
  List<FormError> get errors => validation.errors;

  /// Captures all field values and interaction flags for restoration.
  FormStateSnapshot snapshot() => FormStateSnapshot(
        fields: <String, FormFieldSnapshot>{
          for (final MapEntry<String, FormFieldState<Object?>> entry
              in _fields.entries)
            entry.key: entry.value.snapshot(),
        },
      );

  /// Restores a snapshot created by this form or a compatible form version.
  /// Unknown fields are ignored so adding a field does not invalidate saved
  /// state; fields present in the form but absent from the snapshot are reset.
  void restoreSnapshot(FormStateSnapshot snapshot) {
    _validationGeneration++;
    for (final MapEntry<String, FormFieldState<Object?>> entry
        in _fields.entries) {
      final FormFieldSnapshot? value = snapshot.fields[entry.key];
      if (value == null) {
        entry.value.reset();
      } else {
        entry.value.restoreSnapshot(value);
      }
    }
    _formErrors.clear();
    _submitError = null;
    _setValidationState(FormValidationState.idle);
    _setSubmitState(FormSubmitState.idle);
  }

  /// Validates every registered field.
  bool validate() {
    _validationGeneration++;
    for (final FormFieldState<Object?> field in _fields.values) {
      field.validate();
    }

    _formErrors.clear();
    if (_buildValidationResult().errors.isNotEmpty) return false;

    final T model = _builder();
    for (final FormValidator<T> validator in _validators) {
      final FormError? error = validator(model);
      if (error != null) _formErrors.add(error);
    }

    _setValidationState(
      validation.isValid
          ? FormValidationState.valid
          : FormValidationState.invalid,
    );
    return validation.isValid;
  }

  /// Runs field and form validators, including asynchronous validators.
  Future<bool> validateAsync() async {
    final int generation = ++_validationGeneration;
    _setValidationState(FormValidationState.validating);
    final List<bool> fieldResults = await Future.wait(
      _fields.values
          .map((FormFieldState<Object?> field) => field.validateAsync()),
    );
    if (generation != _validationGeneration) return false;
    if (fieldResults.any((bool result) => !result)) {
      _setValidationState(FormValidationState.invalid);
      return false;
    }

    _formErrors.clear();
    final T model = _builder();
    for (final FormValidator<T> validator in _validators) {
      final FormError? error = validator(model);
      if (error != null) _formErrors.add(error);
    }
    final Duration? debounce = asyncValidationDebounce;
    if (debounce != null && debounce > Duration.zero) {
      await Future<void>.delayed(debounce);
    }
    if (generation != _validationGeneration) return false;
    for (final AsyncFormValidator<T> validator in _asyncValidators) {
      try {
        final FormError? error = await validator(model);
        if (error != null) _formErrors.add(error);
      } on Object {
        _formErrors.add(const FormError(
          code: 'validation.exception',
          message: 'No se pudo validar el formulario',
        ));
      }
      if (generation != _validationGeneration) return false;
    }
    _setValidationState(
      validation.isValid
          ? FormValidationState.valid
          : FormValidationState.invalid,
    );
    return validation.isValid;
  }

  /// Updates multiple fields from one control value.
  ///
  /// The mapper returns raw values keyed by model field name, so each target
  /// field keeps its own parser and validation rules.
  void setCompositeValues(Map<String, Object?> values) {
    for (final MapEntry<String, Object?> entry in values.entries) {
      final FormFieldState<Object?>? field = _fields[entry.key];
      if (field == null) {
        throw ArgumentError.value(entry.key, 'field', 'Unknown form field');
      }
      field.setRawValue(entry.value);
    }
  }

  /// Creates a callback for a control that supplies several model fields.
  void Function(TValue) bindComposite<TValue>(
    Map<String, Object?> Function(TValue value) mapper,
  ) {
    return (TValue value) => setCompositeValues(mapper(value));
  }

  /// Builds the model only after a successful validation.
  T build() {
    if (!validate()) {
      throw StateError('Cannot build an invalid form');
    }

    return _builder();
  }

  /// Validates asynchronously and builds the model only when valid.
  Future<T> buildAsync() async {
    if (!await validateAsync()) {
      throw StateError('Cannot build an invalid form');
    }
    return _builder();
  }

  /// Validates and submits the current model.
  ///
  /// The callback is deliberately supplied by the application so this core
  /// API remains independent of REST, Flutter and any state-management
  /// package. A stale validation pass cannot submit because
  /// [validateAsync] already guards its generation.
  Future<bool> submit(FutureOr<void> Function(T model) action) async {
    if (_submitState == FormSubmitState.submitting) return false;
    _submitError = null;
    _setSubmitState(FormSubmitState.submitting);
    try {
      final T model = await buildAsync();
      await action(model);
      _setSubmitState(FormSubmitState.success);
      return true;
    } on Object catch (error) {
      _submitError = error;
      _setSubmitState(FormSubmitState.failure);
      return false;
    }
  }

  /// Applies field errors returned by a REST endpoint.
  void applyRestError(RestHttpException error) {
    final RestProblemDetails problem = error.problem;
    applyProblemDetails(problem);
  }

  /// Applies an already decoded RFC 7807 payload to this form.
  void applyProblemDetails(RestProblemDetails problem) {
    final String prefix =
        problem.code == null ? 'server' : 'server.${problem.code}';
    applyFieldErrors(problem.validationErrors, codePrefix: prefix);
  }

  /// Applies server messages to matching generated fields.
  void applyFieldErrors(
    Map<String, List<String>> fieldErrors, {
    String codePrefix = 'server.validation',
  }) {
    _validationGeneration++;
    _formErrors.clear();
    for (final MapEntry<String, List<String>> entry in fieldErrors.entries) {
      final FormFieldState<Object?>? field = _findField(entry.key);
      final List<FormError> errors = <FormError>[
        for (final String message in entry.value)
          FormError(code: codePrefix, message: message),
      ];
      if (field == null) {
        _formErrors.addAll(errors);
      } else {
        field.setExternalErrors(errors);
      }
    }
    _setValidationState(FormValidationState.invalid);
  }

  FormFieldState<Object?>? _findField(String path) {
    final FormFieldState<Object?>? direct = _fields[path];
    if (direct != null) return direct;
    final List<String> parts = path
        .split(RegExp(r'[^A-Za-z0-9_]+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    final String leaf = parts.last;
    final String normalized = parts.join('.');
    final FormFieldState<Object?>? exact = _fields[normalized];
    if (exact != null) return exact;
    for (final MapEntry<String, FormFieldState<Object?>> item
        in _fields.entries) {
      if (normalized.endsWith('.${item.key}') ||
          leaf == item.key ||
          path.contains(item.key)) {
        return item.value;
      }
    }
    return null;
  }

  /// Marks every registered field as touched.
  void touchAll() {
    for (final FormFieldState<Object?> field in _fields.values) {
      field.touch();
    }
  }

  /// Restores every registered field to its initial state.
  void reset() {
    _validationGeneration++;
    for (final FormFieldState<Object?> field in _fields.values) {
      field.reset();
    }
    _formErrors.clear();
    _submitError = null;
    _setSubmitState(FormSubmitState.idle);
  }

  /// Releases all registered field states.
  Future<void> dispose() async {
    for (final FormFieldState<Object?> field in _fields.values) {
      await field.dispose();
    }
    await _validationStateController.close();
    await _submitStateController.close();
  }

  FormValidationResult _buildValidationResult() {
    final List<FormError> errors = <FormError>[];
    final Map<String, List<FormError>> fieldErrors =
        <String, List<FormError>>{};

    for (final MapEntry<String, FormFieldState<Object?>> entry
        in _fields.entries) {
      final List<FormError> currentErrors = entry.value.errors;
      if (currentErrors.isEmpty) {
        continue;
      }

      fieldErrors[entry.key] = currentErrors;
      errors.addAll(currentErrors);
    }

    errors.addAll(_formErrors);

    return FormValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
      fieldErrors: fieldErrors,
    );
  }

  void _setValidationState(FormValidationState state) {
    _validationState = state;
    if (!_validationStateController.isClosed) {
      _validationStateController.add(state);
    }
  }

  void _setSubmitState(FormSubmitState state) {
    _submitState = state;
    if (!_submitStateController.isClosed) {
      _submitStateController.add(state);
    }
  }
}
