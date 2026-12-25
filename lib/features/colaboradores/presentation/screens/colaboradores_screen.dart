import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/security/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../obras/models/obra_model.dart';
import '../../data/colaboradores_repository.dart';
import '../../models/colaborador_model.dart';

class ColaboradoresScreen extends StatefulWidget {
  const ColaboradoresScreen({super.key, required this.obra});

  final ObraModel obra;

  @override
  State<ColaboradoresScreen> createState() => _ColaboradoresScreenState();
}

class _ColaboradoresScreenState extends State<ColaboradoresScreen> {
  final ColaboradoresRepository _repository = const ColaboradoresRepository();

  bool _loading = true;
  String? _error;
  List<ColaboradorModel> _colaboradores = const [];

  bool get _isAdmin => SessionManager.instance.usuario?.rol == 'admin';

  @override
  void initState() {
    super.initState();
    _cargarColaboradores();
  }

  Future<void> _cargarColaboradores() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repository.obtenerColaboradores(widget.obra.id);
      if (!mounted) return;
      setState(() => _colaboradores = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _abrirInvitarSheet() async {
    final result = await showModalBottomSheet<InvitacionResultado>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _InvitarColaboradorSheet(
        obraId: widget.obra.id,
        repository: _repository,
      ),
    );
    if (result == null || !mounted) return;

    await _cargarColaboradores();
    if (!mounted) return;

    if (result.usuarioCreado &&
        result.passwordTemporal != null &&
        result.passwordTemporal!.isNotEmpty) {
      await _mostrarPasswordTemporal(result);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${result.colaborador.nombre} agregado al equipo.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _mostrarPasswordTemporal(InvitacionResultado result) async {
    final pass = result.passwordTemporal!;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Colaborador invitado',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se creó la cuenta para ${result.colaborador.correo}. Comparte esta contraseña temporal:',
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      pass,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copiar',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: pass));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Contraseña copiada.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Equipo',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              widget.obra.nombre,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            onPressed: _cargarColaboradores,
          ),
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _abrirInvitarSheet,
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text(
                'Invitar',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _cargarColaboradores,
        color: AppColors.primary,
        child: _loading
            ? const Center(child: CupertinoActivityIndicator(radius: 14))
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 60),
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _cargarColaboradores,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  )
                : _colaboradores.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(32),
                        children: [
                          const SizedBox(height: 70),
                          Center(
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: const Icon(
                                Icons.groups_outlined,
                                size: 34,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Sin colaboradores aún',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Invita ingenieros o residentes para colaborar en esta obra.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                        itemCount: _colaboradores.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final colab = _colaboradores[index];
                          return _ColaboradorCard(colaborador: colab);
                        },
                      ),
      ),
    );
  }
}

class _ColaboradorCard extends StatelessWidget {
  const _ColaboradorCard({required this.colaborador});

  final ColaboradorModel colaborador;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              colaborador.iniciales,
              style: const TextStyle(
                color: AppColors.textOnPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  colaborador.nombre,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  colaborador.correo,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (colaborador.telefono != null &&
                    colaborador.telefono!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    colaborador.telefono!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (colaborador.puedeRegistrarGastos)
                      const _PermisoChip(
                        label: 'Gastos',
                        icon: Icons.receipt_long_rounded,
                      ),
                    if (colaborador.puedeSubirEvidencias)
                      const _PermisoChip(
                        label: 'Fotos',
                        icon: Icons.photo_library_outlined,
                      ),
                    if (colaborador.puedeVerPlanos)
                      const _PermisoChip(
                        label: 'Planos',
                        icon: Icons.architecture_rounded,
                      ),
                    if (colaborador.puedeVerReportes)
                      const _PermisoChip(
                        label: 'Reportes',
                        icon: Icons.pie_chart_outline_rounded,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermisoChip extends StatelessWidget {
  const _PermisoChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textPrimary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _InvitarColaboradorSheet extends StatefulWidget {
  const _InvitarColaboradorSheet({
    required this.obraId,
    required this.repository,
  });

  final String obraId;
  final ColaboradoresRepository repository;

  @override
  State<_InvitarColaboradorSheet> createState() =>
      _InvitarColaboradorSheetState();
}

class _InvitarColaboradorSheetState extends State<_InvitarColaboradorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _permGastos = false;
  bool _permFotos = true;
  bool _permPlanos = false;
  bool _permReportes = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  List<ColaboradorModel> _anteriores = const [];
  ColaboradorModel? _selectedExisting;
  bool _loadingAnteriores = true;

  @override
  void initState() {
    super.initState();
    _cargarAnteriores();
  }

  Future<void> _cargarAnteriores() async {
    try {
      final list = await widget.repository.obtenerTodosColaboradores();
      if (!mounted) return;
      setState(() {
        _anteriores = list;
        _loadingAnteriores = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingAnteriores = false);
    }
  }

  void _seleccionarAnterior(ColaboradorModel c) {
    setState(() {
      if (_selectedExisting?.id == c.id) {
        _selectedExisting = null;
        _nombreCtrl.clear();
        _correoCtrl.clear();
        _telefonoCtrl.clear();
        return;
      }
      _selectedExisting = c;
      _nombreCtrl.text = c.nombre;
      _correoCtrl.text = c.correo;
      _telefonoCtrl.text = c.telefono ?? '';
      _passwordCtrl.clear();
      _error = null;
    });
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _correoCtrl.dispose();
    _telefonoCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final res = await widget.repository.invitarColaborador(
        obraId: widget.obraId,
        nombre: _nombreCtrl.text,
        correo: _correoCtrl.text,
        telefono: _telefonoCtrl.text,
        passwordTemporal: _passwordCtrl.text,
        puedeRegistrarGastos: _permGastos,
        puedeSubirEvidencias: _permFotos,
        puedeVerPlanos: _permPlanos,
        puedeVerReportes: _permReportes,
      );
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.inputBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Invitar colaborador',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              if (!_loadingAnteriores && _anteriores.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Colaboradores anteriores (toca para re-invitar)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 52,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _anteriores.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final c = _anteriores[idx];
                      final isSelected = _selectedExisting?.id == c.id;
                      final dotColor = c.activo
                          ? AppColors.success
                          : const Color(0xFFD97706);
                      return InkWell(
                        onTap: () => _seleccionarAnterior(c),
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : const Color(0xFFE0E0E8),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    c.nombre,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? AppColors.textOnPrimary
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    c.activo
                                        ? '${c.telefono ?? c.correo} · Activo'
                                        : '${c.telefono ?? c.correo} · Suspendido',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: isSelected
                                          ? const Color(0xFFD1D1D6)
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_selectedExisting != null &&
                    !_selectedExisting!.activo) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Text(
                      'Este colaborador estaba suspendido y se reactivará automáticamente al asignarlo.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _nombreCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration('Nombre completo'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _correoCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration('Correo electrónico (opcional)'),
                validator: (v) {
                  final text = v?.trim() ?? '';
                  if (text.isNotEmpty && !text.contains('@')) {
                    return 'Ingresa un correo válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _telefonoCtrl,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration('Número de celular'),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digits.length < 8) {
                    return 'Ingresa un número de celular válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                decoration: _inputDecoration(
                  _selectedExisting != null
                      ? 'Contraseña (opcional, ya tiene cuenta)'
                      : 'Contraseña de acceso',
                ).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppColors.iconSubtle,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (v) {
                  if (_selectedExisting != null && (v == null || v.isEmpty)) {
                    return null;
                  }
                  if (v == null || v.length < 6) {
                    return 'La contraseña debe tener al menos 6 caracteres';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Permisos en la obra',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ver y registrar gastos'),
                subtitle: const Text(
                  'Si se apaga, no verá montos ni presupuesto',
                  style: TextStyle(fontSize: 12),
                ),
                value: _permGastos,
                activeTrackColor: AppColors.primary,
                onChanged: (v) => setState(() => _permGastos = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Subir evidencias (fotos)'),
                value: _permFotos,
                activeTrackColor: AppColors.primary,
                onChanged: (v) => setState(() => _permFotos = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ver y descargar planos'),
                value: _permPlanos,
                activeTrackColor: AppColors.primary,
                onChanged: (v) => setState(() => _permPlanos = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ver resumen y reportes (Excel)'),
                value: _permReportes,
                activeTrackColor: AppColors.primary,
                onChanged: (v) => setState(() => _permReportes = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _enviar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _submitting
                      ? const CupertinoActivityIndicator(
                          color: AppColors.textOnPrimary,
                        )
                      : const Text(
                          'Enviar invitación',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}
