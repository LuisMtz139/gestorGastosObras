import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_gastos_obras/app.dart';

void main() {
  testWidgets('Renderiza pantalla de inicio de sesión', (tester) async {
    await tester.pumpWidget(const GestorGastosApp());
    await tester.pumpAndSettle();

    expect(find.text('Iniciar sesión'), findsWidgets);
    expect(find.text('Correo o celular'), findsOneWidget);
    expect(find.text('Contraseña'), findsOneWidget);
  });
}
