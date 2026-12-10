/// Lifecycle state of a form submission.
enum FormSubmitState {
  /// No submission has been attempted, or the form has been reset.
  idle,

  /// The form is validating and/or sending its model.
  submitting,

  /// The submit callback completed successfully.
  success,

  /// Validation or the submit callback failed.
  failure,
}
