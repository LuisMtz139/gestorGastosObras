import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/security/session_manager.dart';
import '../../../../core/storage/offline_cache.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../obras/models/obra_model.dart';
import '../../data/planos_repository.dart';
import '../../models/plano_model.dart';

class PlanosScreen extends StatefulWidget {
  const PlanosScreen({super.key, required this.obra});

  final ObraModel obra;

  @override
  State<PlanosScreen> createState() => _PlanosScreenState();
}

class _PlanosScreenState extends State<PlanosScreen> {
  final PlanosRepository _repository = const PlanosRepository();

  bool _loading = true;
  String? _error;
  String _selectedEspecialidad = 'todos';
  List<PlanoModel> _planos = const [];
  Map<String, String> _planosLocales = const {};
  final Set<String> _descargando = <String>{};

  static const _especialidades = <(String, String)>[
    ('todos', 'Todos'),
    ('arquitectonico', 'Arquitectónico'),
    ('estructural', 'Estructural'),
    ('hidrosanitario', 'Hidrosanitario'),
    ('electrico', 'Eléctrico'),
  ];

  @override
  void initState() {
    super.initState();
    _cargarPlanos();
  }

  Future<void> _cargarPlanos() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repository.obtenerPlanos(
        widget.obra.id,
        especialidad:
            _selectedEspecialidad == 'todos' ? null : _selectedEspecialidad,
      );
      final locales = await OfflineCache.instance.getPlanosLocales();
      final verificados = <String, String>{};
      for (final entry in locales.entries) {
        if (await File(entry.value).exists()) {
          verificados[entry.key] = entry.value;
        }
      }
      if (!mounted) return;
      setState(() {
        _planos = list;
        _planosLocales = verificados;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _descargarPlano(PlanoModel plano) async {
    if (_descargando.contains(plano.id)) return;
    final resolvedUrl = ApiConfig.resolveUrl(plano.url);
    if (resolvedUrl.isEmpty) return;

    setState(() => _descargando.add(plano.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      final headers = <String, String>{};
      final token = SessionManager.instance.token;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      final response = await http
          .get(Uri.parse(resolvedUrl), headers: headers)
          .timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final dir = await getApplicationDocumentsDirectory();
      final planosDir = Directory('${dir.path}${Platform.pathSeparator}planos');
      if (!await planosDir.exists()) {
        await planosDir.create(recursive: true);
      }

      final uriPath = Uri.tryParse(resolvedUrl)?.path ?? '';
      final ext = uriPath.contains('.') ? '.${uriPath.split('.').last}' : '.pdf';
      final safeCode =
          plano.codigoPlano.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final file = File(
        '${planosDir.path}${Platform.pathSeparator}${safeCode}_${plano.id}$ext',
      );
      await file.writeAsBytes(response.bodyBytes, flush: true);
      await OfflineCache.instance.saveLocalPlanoPath(plano.id, file.path);

      if (!mounted) return;
      setState(() {
        _planosLocales = {..._planosLocales, plano.id: file.path};
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text('Plano "${plano.codigoPlano}" disponible offline.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('No se pudo descargar el plano: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _descargando.remove(plano.id));
    }
  }

  void _abrirDetallePlano(PlanoModel plano) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PlanoDetailSheet(plano: plano),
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
              'Planos',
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
            onPressed: _cargarPlanos,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (value, label) in _especialidades)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _selectedEspecialidad == value,
                        onSelected: (_) {
                          if (_selectedEspecialidad == value) return;
                          setState(() => _selectedEspecialidad = value);
                          _cargarPlanos();
                        },
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.background,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _selectedEspecialidad == value
                              ? AppColors.textOnPrimary
                              : AppColors.textPrimary,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _cargarPlanos,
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
                              onPressed: _cargarPlanos,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        )
                      : _planos.isEmpty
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
                                      Icons.architecture_outlined,
                                      size: 34,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Sin planos disponibles',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Los planos técnicos de esta especialidad aparecerán aquí.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                              itemCount: _planos.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final plano = _planos[index];
                                return _PlanoCard(
                                  plano: plano,
                                  isOffline:
                                      _planosLocales.containsKey(plano.id),
                                  isDownloading:
                                      _descargando.contains(plano.id),
                                  onDownload: () => _descargarPlano(plano),
                                  onTap: () => _abrirDetallePlano(plano),
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanoCard extends StatelessWidget {
  const _PlanoCard({
    required this.plano,
    required this.onTap,
    required this.isOffline,
    required this.isDownloading,
    required this.onDownload,
  });

  final PlanoModel plano;
  final VoidCallback onTap;
  final bool isOffline;
  final bool isDownloading;
  final VoidCallback onDownload;

  IconData _specialtyIcon(String especialidad) {
    switch (especialidad.toLowerCase()) {
      case 'arquitectonico':
      case 'arquitectónico':
        return Icons.architecture_rounded;
      case 'estructural':
        return Icons.foundation_rounded;
      case 'hidrosanitario':
        return Icons.water_drop_outlined;
      case 'electrico':
      case 'eléctrico':
        return Icons.bolt_rounded;
      default:
        return Icons.description_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final versionText =
        plano.version.startsWith('v') ? plano.version : 'v${plano.version}';

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _specialtyIcon(plano.especialidad),
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plano.titulo,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${plano.codigoPlano} · ${plano.especialidadLabel}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            versionText,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          plano.tamanoFormateado,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (isOffline) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF3),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.offline_pin_rounded,
                                  size: 12,
                                  color: AppColors.success,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Offline',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (!isOffline)
                isDownloading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: CupertinoActivityIndicator(radius: 9),
                      )
                    : TextButton.icon(
                        onPressed: onDownload,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        icon: const Icon(Icons.download_rounded, size: 17),
                        label: const Text(
                          'Descargar',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanoDetailSheet extends StatelessWidget {
  const _PlanoDetailSheet({required this.plano});

  final PlanoModel plano;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = ApiConfig.resolveUrl(plano.url);
    final versionText =
        plano.version.startsWith('v') ? plano.version : 'v${plano.version}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  plano.titulo,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  versionText,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textOnPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${plano.codigoPlano} · ${plano.especialidadLabel} · ${plano.tamanoFormateado}',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          if (plano.isImage && resolvedUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 220,
                width: double.infinity,
                color: AppColors.background,
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Image.network(
                    resolvedUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(
                        child: CupertinoActivityIndicator(radius: 12),
                      );
                    },
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 40,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_outlined,
                      color: AppColors.error,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Documento PDF listo para caché offline',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Próximamente podrás descargarlo y consultarlo sin conexión en obra.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (plano.notasCambios != null && plano.notasCambios!.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Notas de revisión',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plano.notasCambios!,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (plano.creadoEn.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Actualizado: ${plano.creadoEn}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
