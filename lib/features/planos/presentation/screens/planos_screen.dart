import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/security/session_manager.dart';
import '../../../../core/storage/offline_cache.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_downloader.dart';
import '../../../../core/utils/web_open.dart';
import '../../../obras/models/obra_model.dart';
import '../../data/planos_repository.dart';
import '../../models/plano_model.dart';

const MethodChannel _planosFilesChannel =
    MethodChannel('com.controlobras.gestor_gastos_obras/files');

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

    if (kIsWeb) {
      final safeCode =
          plano.codigoPlano.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final uriPath = Uri.tryParse(resolvedUrl)?.path ?? '';
      final ext = uriPath.contains('.')
          ? '.${uriPath.split('.').last.toLowerCase()}'
          : (plano.isImage ? '.jpg' : '.pdf');
      triggerBrowserDownload(resolvedUrl, '$safeCode$ext');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Descargando "${plano.codigoPlano}"...'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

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

      // Usar directorio soportado por FileProvider (<external-files-path> o <cache-path>).
      final Directory dir = Platform.isAndroid
          ? ((await getExternalStorageDirectory()) ??
              await getTemporaryDirectory())
          : await getApplicationDocumentsDirectory();
      final planosDir = Directory('${dir.path}${Platform.pathSeparator}planos');
      if (!await planosDir.exists()) {
        await planosDir.create(recursive: true);
      }

      final uriPath = Uri.tryParse(resolvedUrl)?.path ?? '';
      final ext = uriPath.contains('.')
          ? '.${uriPath.split('.').last.toLowerCase()}'
          : (plano.isImage ? '.jpg' : '.pdf');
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

  Future<String?> _asegurarArchivoLocal(PlanoModel plano) async {
    var path = _planosLocales[plano.id];
    final invalidOldPath = path != null && path.contains('/app_flutter/');
    if (path == null || invalidOldPath || !await File(path).exists()) {
      await _descargarPlano(plano);
      path = _planosLocales[plano.id];
    }
    return path;
  }

  void _abrirDetallePlano(PlanoModel plano) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PlanoDetailSheet(
        plano: plano,
        localPath: _planosLocales[plano.id],
        onOpenInApp: () async {
          if (kIsWeb) {
            final resolvedUrl = ApiConfig.resolveUrl(plano.url);
            if (resolvedUrl.isEmpty || !mounted) return;
            if (plano.isImage) {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _InAppPlanoViewerScreen(
                    plano: plano,
                    filePath: '',
                    networkUrl: resolvedUrl,
                    mimeType: plano.tipoMime,
                  ),
                ),
              );
            } else {
              openUrlInNewTab(resolvedUrl);
            }
            return;
          }
          final path = await _asegurarArchivoLocal(plano);
          if (path != null && mounted) {
            final mime = _mimeTypeForPlano(plano, path);
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _InAppPlanoViewerScreen(
                  plano: plano,
                  filePath: path,
                  mimeType: mime,
                ),
              ),
            );
          }
        },
        onDownloadAndOpen: () async {
          if (kIsWeb) {
            final resolvedUrl = ApiConfig.resolveUrl(plano.url);
            if (resolvedUrl.isNotEmpty) {
              openUrlInNewTab(resolvedUrl);
            }
            return;
          }
          final path = await _asegurarArchivoLocal(plano);
          if (path != null && mounted) {
            final mime = _mimeTypeForPlano(plano, path);
            await abrirArchivoExterno(
              context,
              filePath: path,
              mimeType: mime,
            );
          }
        },
      ),
    );
  }

  Future<void> _abrirSubirPlano() async {
    final uploaded = await showModalBottomSheet<PlanoModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SubirPlanoSheet(
        obraId: widget.obra.id,
        defaultEspecialidad: _selectedEspecialidad == 'todos'
            ? 'arquitectonico'
            : _selectedEspecialidad,
        repository: _repository,
      ),
    );
    if (uploaded == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Plano "${uploaded.titulo}" subido correctamente.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await _cargarPlanos();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton(
        onPressed: _abrirSubirPlano,
        tooltip: 'Subir plano',
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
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
  const _PlanoDetailSheet({
    required this.plano,
    this.localPath,
    this.onOpenInApp,
    this.onDownloadAndOpen,
  });

  final PlanoModel plano;
  final String? localPath;
  final Future<void> Function()? onOpenInApp;
  final Future<void> Function()? onDownloadAndOpen;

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
          if (onOpenInApp != null || onDownloadAndOpen != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                if (onOpenInApp != null)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onOpenInApp!();
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: const Text('Ver en la app'),
                    ),
                  ),
                if (onOpenInApp != null && onDownloadAndOpen != null)
                  const SizedBox(width: 10),
                if (onDownloadAndOpen != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onDownloadAndOpen!();
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: const Text('Lector externo'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SubirPlanoSheet extends StatefulWidget {
  const _SubirPlanoSheet({
    required this.obraId,
    required this.defaultEspecialidad,
    required this.repository,
  });

  final String obraId;
  final String defaultEspecialidad;
  final PlanosRepository repository;

  @override
  State<_SubirPlanoSheet> createState() => _SubirPlanoSheetState();
}

class _SubirPlanoSheetState extends State<_SubirPlanoSheet> {
  final _tituloCtrl = TextEditingController();
  final _codigoCtrl = TextEditingController();
  final _versionCtrl = TextEditingController(text: 'v1.0');
  final _notasCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  late String _especialidad;
  File? _selectedFile;
  String? _selectedFileName;
  bool _picking = false;
  bool _saving = false;
  String? _error;

  static const _especialidades = <(String, String)>[
    ('arquitectonico', 'Arquitectónico'),
    ('estructural', 'Estructural'),
    ('hidrosanitario', 'Hidrosanitario'),
    ('electrico', 'Eléctrico'),
  ];

  @override
  void initState() {
    super.initState();
    _especialidad = widget.defaultEspecialidad;
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _codigoCtrl.dispose();
    _versionCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDocumento() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result =
          await _planosFilesChannel.invokeMapMethod<String, dynamic>('pickFile');
      if (result == null || !mounted) return;
      final path = result['path']?.toString();
      final name = result['name']?.toString();
      if (path != null && path.isNotEmpty) {
        setState(() {
          _selectedFile = File(path);
          _selectedFileName = name ?? path.split(Platform.pathSeparator).last;
          if (_tituloCtrl.text.trim().isEmpty && _selectedFileName != null) {
            final noExt = _selectedFileName!.replaceAll(RegExp(r'\.[^.]+$'), '');
            _tituloCtrl.text = noExt;
          }
        });
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.message ?? 'No se pudo seleccionar el archivo.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickImagen(ImageSource source) async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final img = await _picker.pickImage(source: source, imageQuality: 90);
      if (img == null || !mounted) return;
      setState(() {
        _selectedFile = File(img.path);
        _selectedFileName = img.name;
      });
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _subir() async {
    final titulo = _tituloCtrl.text.trim();
    if (_selectedFile == null || _selectedFileName == null) {
      setState(() => _error = 'Selecciona un archivo PDF o imagen de plano.');
      return;
    }
    if (titulo.isEmpty) {
      setState(() => _error = 'Ingresa un título para el plano.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.subirPlano(
        obraId: widget.obraId,
        file: _selectedFile!,
        fileName: _selectedFileName!,
        titulo: titulo,
        especialidad: _especialidad,
        codigoPlano: _codigoCtrl.text,
        version: _versionCtrl.text,
        notasCambios: _notasCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
            'Subir plano',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 14),
          // Selector de archivo / imagen
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE0E0E8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_selectedFile != null && _selectedFileName != null) ...[
                  if (_isLocalImage(_selectedFileName!)) ...[
                    GestureDetector(
                      onTap: () {
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => Dialog(
                            backgroundColor: Colors.black,
                            insetPadding: const EdgeInsets.all(12),
                            child: Stack(
                              children: [
                                InteractiveViewer(
                                  minScale: 0.8,
                                  maxScale: 4.5,
                                  child: Image.file(
                                    _selectedFile!,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                    ),
                                    onPressed: () => Navigator.of(ctx).pop(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 150,
                          width: double.infinity,
                          color: Colors.black,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(
                                _selectedFile!,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xAA000000),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.zoom_in_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Ver',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      const Icon(
                        Icons.insert_drive_file_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedFileName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _selectedFile = null;
                          _selectedFileName = null;
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _picking ? null : _pickDocumento,
                        icon: const Icon(Icons.upload_file_rounded, size: 17),
                        label: const Text(
                          'PDF / Doc',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _picking
                            ? null
                            : () => _pickImagen(ImageSource.gallery),
                        icon: const Icon(Icons.photo_outlined, size: 17),
                        label: const Text(
                          'Imagen',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'Tomar foto',
                      onPressed: _picking
                          ? null
                          : () => _pickImagen(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _tituloCtrl,
            decoration: const InputDecoration(
              labelText: 'Título del plano',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _especialidad,
            decoration: const InputDecoration(
              labelText: 'Especialidad',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final (value, label) in _especialidades)
                DropdownMenuItem(value: value, child: Text(label)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _especialidad = v);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codigoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Código (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _versionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Versión',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notasCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Notas de cambios (opcional)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _saving ? null : _subir,
            child: _saving
                ? const CupertinoActivityIndicator(
                    color: AppColors.textOnPrimary,
                  )
                : const Text('Subir plano'),
          ),
        ],
      ),
    );
  }
}


bool _isLocalImage(String name) {
  final lower = name.toLowerCase();
  return lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png') ||
      lower.endsWith('.webp') ||
      lower.endsWith('.heic') ||
      lower.endsWith('.heif') ||
      lower.endsWith('.gif') ||
      lower.endsWith('.bmp');
}

String _mimeTypeForPlano(PlanoModel plano, String filePath) {
  final lower = filePath.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'image/heic';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.bmp')) return 'image/bmp';
  if (lower.endsWith('.dwg')) return 'application/acad';
  if (lower.endsWith('.dxf')) return 'application/dxf';
  if (plano.tipoMime.isNotEmpty) return plano.tipoMime;
  return '*/*';
}


/// Visor nativo dentro de la app para planos en PDF (vía PdfRenderer) e imágenes.
class _InAppPlanoViewerScreen extends StatefulWidget {
  const _InAppPlanoViewerScreen({
    required this.plano,
    required this.filePath,
    required this.mimeType,
    this.networkUrl,
  });

  final PlanoModel plano;
  final String filePath;
  final String mimeType;
  final String? networkUrl;

  @override
  State<_InAppPlanoViewerScreen> createState() =>
      _InAppPlanoViewerScreenState();
}

class _InAppPlanoViewerScreenState extends State<_InAppPlanoViewerScreen> {
  bool _loading = true;
  String? _error;
  int _pageCount = 0;
  int _currentPage = 0;
  Uint8List? _pdfPageBytes;

  bool get _isPdf =>
      widget.filePath.toLowerCase().endsWith('.pdf') ||
      widget.mimeType.toLowerCase() == 'application/pdf';

  bool get _isImage =>
      widget.mimeType.toLowerCase().startsWith('image/') ||
      _isLocalImage(widget.filePath);

  @override
  void initState() {
    super.initState();
    if (_isPdf) {
      _initPdf();
    } else {
      _loading = false;
    }
  }

  Future<void> _initPdf() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final count = await _planosFilesChannel.invokeMethod<int>(
            'getPdfPageCount',
            {'path': widget.filePath},
          ) ??
          0;
      if (count <= 0) {
        throw Exception('El PDF no contiene páginas legibles.');
      }
      if (!mounted) return;
      _pageCount = count;
      await _loadPdfPage(0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadPdfPage(int index) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await _planosFilesChannel.invokeMethod<Uint8List>(
        'renderPdfPage',
        {'path': widget.filePath, 'pageIndex': index},
      );
      if (!mounted) return;
      setState(() {
        _currentPage = index;
        _pdfPageBytes = bytes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.plano.titulo,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(
              _isPdf && _pageCount > 0
                  ? 'Página ${_currentPage + 1} de $_pageCount'
                  : widget.plano.codigoPlano,
              style: const TextStyle(fontSize: 11.5, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Abrir en lector externo',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () {
              if (kIsWeb &&
                  widget.networkUrl != null &&
                  widget.networkUrl!.isNotEmpty) {
                openUrlInNewTab(widget.networkUrl!);
                return;
              }
              abrirArchivoExterno(
                context,
                filePath: widget.filePath,
                mimeType: widget.mimeType,
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _buildBody(),
          ),
          if (_isPdf && _pageCount > 1)
            Container(
              color: const Color(0xFF161618),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: (_currentPage > 0 && !_loading)
                        ? () => _loadPdfPage(_currentPage - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Anterior'),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                  ),
                  Text(
                    '${_currentPage + 1} / $_pageCount',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: (_currentPage < _pageCount - 1 && !_loading)
                        ? () => _loadPdfPage(_currentPage + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Siguiente'),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CupertinoActivityIndicator(radius: 14, color: Colors.white),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.white54,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => abrirArchivoExterno(
                  context,
                  filePath: widget.filePath,
                  mimeType: widget.mimeType,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Abrir con lector externo'),
              ),
            ],
          ),
        ),
      );
    }
    if (_isImage) {
      final netUrl = widget.networkUrl;
      return Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5.0,
          child: (netUrl != null && netUrl.isNotEmpty)
              ? Image.network(
                  netUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const CupertinoActivityIndicator(
                      radius: 14,
                      color: Colors.white,
                    );
                  },
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white54,
                    size: 64,
                  ),
                )
              : Image.file(
                  File(widget.filePath),
                  fit: BoxFit.contain,
                ),
        ),
      );
    }
    if (_isPdf && _pdfPageBytes != null) {
      return Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5.0,
          child: Image.memory(
            _pdfPageBytes!,
            fit: BoxFit.contain,
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.insert_drive_file_outlined,
              color: Colors.white54,
              size: 56,
            ),
            const SizedBox(height: 12),
            const Text(
              'Este formato requiere un visor especializado (por ejemplo CAD).',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => abrirArchivoExterno(
                context,
                filePath: widget.filePath,
                mimeType: widget.mimeType,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Abrir con lector externo'),
            ),
          ],
        ),
      ),
    );
  }
}
