import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('resource transitions publish state diagnostics', () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.clear();
    diagnostics.configure(enabled: true, publishToVmService: false);
    final ResourceController<String> controller = ResourceController<String>(
      loader: (_) async => 'ok',
      diagnostics: diagnostics,
    );

    await controller.load();

    expect(
      diagnostics.snapshot.map((DiagnosticEvent event) => event.operation),
      containsAll(<String>['resource.loading', 'resource.data']),
    );
    await controller.dispose();
    diagnostics.configure(enabled: false);
    diagnostics.clear();
  });
}
