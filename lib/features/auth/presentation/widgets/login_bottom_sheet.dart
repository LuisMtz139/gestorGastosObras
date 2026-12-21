import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Hoja inferior blanca de inicio de sesión estilo iOS minimalista.
class LoginBottomSheet extends StatefulWidget {
  const LoginBottomSheet({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.onSubmit,
    this.isLoading = false,
    this.errorMessage,
    this.onClose,
    this.onTapTerms,
    this.onTapPrivacy,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onClose;
  final VoidCallback? onTapTerms;
  final VoidCallback? onTapPrivacy;

  @override
  State<LoginBottomSheet> createState() => _LoginBottomSheetState();
}

class _LoginBottomSheetState extends State<LoginBottomSheet> {
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(_onFocusChanged);
    _passwordFocus.addListener(_onFocusChanged);
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => widget.onTapTerms?.call();
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => widget.onTapPrivacy?.call();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _emailFocus
      ..removeListener(_onFocusChanged)
      ..dispose();
    _passwordFocus
      ..removeListener(_onFocusChanged)
      ..dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 24,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          bottomInset > 0 ? bottomInset + 12 : 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Botón circular de cierre en esquina superior derecha
            Align(
              alignment: Alignment.centerRight,
              child: Material(
                color: AppColors.closeButtonBg,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onClose ?? () => FocusScope.of(context).unfocus(),
                  child: const SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(
                      Icons.close_rounded,
                      size: 19,
                      color: AppColors.iconSubtle,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 6),

            // Título
            const Text(
              'Iniciar sesión',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.6,
                height: 1.15,
              ),
            ),

            const SizedBox(height: 10),

            // Subtítulo
            const Text(
              'Ingresa tus datos para acceder a tus\nobras y gastos',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
                height: 1.38,
              ),
            ),

            const SizedBox(height: 26),

            // Campo: Correo electrónico o celular
            _StackedInputCard(
              focusNode: _emailFocus,
              label: 'Correo o celular',
              hintText: 'ejemplo@empresa.com o 9617288550',
              leadingIcon: Icons.person_outline_rounded,
              controller: widget.emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
                AutofillHints.telephoneNumber,
              ],
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),

            const SizedBox(height: 14),

            // Campo: Contraseña
            _StackedInputCard(
              focusNode: _passwordFocus,
              label: 'Contraseña',
              hintText: '••••••••',
              leadingIcon: Icons.lock_outline_rounded,
              controller: widget.passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => widget.onSubmit(),
              trailing: GestureDetector(
                onTap: () => setState(() => _obscurePassword = !_obscurePassword),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 22,
                    color: AppColors.iconSubtle,
                  ),
                ),
              ),
            ),

            if (widget.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                widget.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Botón principal negro sólido
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: widget.isLoading ? null : widget.onSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.7),
                  foregroundColor: AppColors.textOnPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: widget.isLoading
                    ? const CupertinoActivityIndicator(
                        color: AppColors.textOnPrimary,
                      )
                    : const Text(
                        'Iniciar sesión',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 20),

            // Pie legal con enlaces subrayados
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                  children: [
                    const TextSpan(text: 'Al continuar, aceptas los '),
                    TextSpan(
                      text: 'Términos y\nCondiciones',
                      recognizer: _termsRecognizer,
                      style: const TextStyle(
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.textSecondary,
                      ),
                    ),
                    const TextSpan(text: ' y la '),
                    TextSpan(
                      text: 'Política de Privacidad',
                      recognizer: _privacyRecognizer,
                      style: const TextStyle(
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de entrada con ícono izquierdo, etiqueta fija superior y campo de texto.
class _StackedInputCard extends StatelessWidget {
  const _StackedInputCard({
    required this.focusNode,
    required this.label,
    required this.hintText,
    required this.leadingIcon,
    required this.controller,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.trailing,
  });

  final FocusNode focusNode;
  final String label;
  final String hintText;
  final IconData leadingIcon;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isFocused = focusNode.hasFocus;

    return GestureDetector(
      onTap: focusNode.requestFocus,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isFocused
                ? AppColors.inputBorderFocused
                : AppColors.inputBorder,
            width: isFocused ? 1.35 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              leadingIcon,
              size: 22,
              color: AppColors.iconMuted,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  TextField(
                    focusNode: focusNode,
                    controller: controller,
                    obscureText: obscureText,
                    obscuringCharacter: '•',
                    keyboardType: keyboardType,
                    textInputAction: textInputAction,
                    autofillHints: autofillHints,
                    onSubmitted: onSubmitted,
                    autocorrect: false,
                    enableSuggestions: !obscureText,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: AppColors.textPrimary,
                      letterSpacing: obscureText ? 2.2 : 0,
                      height: 1.25,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      hintText: hintText,
                      hintStyle: TextStyle(
                        fontSize: 14.5,
                        color: AppColors.textSecondary,
                        letterSpacing: obscureText ? 2.2 : 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
