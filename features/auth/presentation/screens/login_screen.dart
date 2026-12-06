import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/auth_controller.dart';
import '../widgets/doodle_background.dart';
import '../widgets/login_bottom_sheet.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  static const String routeName = '/login';

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final AuthController _controller = AuthController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  late final AnimationController _sheetAnimController;
  late final Animation<Offset> _sheetSlideAnimation;
  late final Animation<double> _sheetFadeAnimation;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_controller.clearError);
    _passwordController.addListener(_controller.clearError);

    _sheetAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 580),
    );

    _sheetSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _sheetAnimController,
        curve: Curves.easeOutCubic,
      ),
    );

    _sheetFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _sheetAnimController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _sheetAnimController.forward();
      }
    });
  }


  @override
  void dispose() {
    _sheetAnimController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    final ok = await _controller.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted || !ok) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Sesión iniciada como ${_emailController.text.trim()}'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showLegalNotice(String title) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: const Text(
          'Documento legal pendiente de vincular desde la configuración de la empresa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            // Fondo superior con doodles y logo 3D
            Positioned.fill(
              child: DoodleBackground(
                logoVerticalAlignment: keyboardOpen ? 0.17 : 0.295,
              ),
            ),

            // Bottom sheet con animación de entrada de abajo hacia arriba
            Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SlideTransition(
                  position: _sheetSlideAnimation,
                  child: FadeTransition(
                    opacity: _sheetFadeAnimation,
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: ListenableBuilder(
                        listenable: _controller,
                        builder: (context, _) {
                          return LoginBottomSheet(
                            emailController: _emailController,
                            passwordController: _passwordController,
                            isLoading: _controller.isLoading,
                            errorMessage: _controller.errorMessage,
                            onSubmit: _handleSubmit,
                            onClose: () => FocusScope.of(context).unfocus(),
                            onTapTerms: () =>
                                _showLegalNotice('Términos y Condiciones'),
                            onTapPrivacy: () =>
                                _showLegalNotice('Política de Privacidad'),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
