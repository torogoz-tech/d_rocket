/// Lifecycle of a multi-step form coordinator.
enum FormWizardStatus {
  idle,
  validating,
  active,
  completed,
  failed,
  disposed,
}
