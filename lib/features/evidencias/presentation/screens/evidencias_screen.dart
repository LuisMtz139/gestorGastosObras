import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../obras/models/obra_model.dart';
import '../../data/evidencias_repository.dart';
import '../../models/evidencia_model.dart';

class EvidenciasScreen extends StatefulWidget {
  const EvidenciasScreen({super.key, required this.obra});

  final ObraModel obra;

  @override
  State<EvidenciasScreen> createState() => _EvidenciasScreenState();
}

class _EvidenciasScreenState extends State<EvidenciasScreen> {
  final EvidenciasRepository _repository = const EvidenciasRepository();
  final ImagePicker _picker = ImagePicker();

  bool _loading = true;
  bool _uploading = false;
  String? _error;
  String _selectedFilter = 'todas'; // todas | obra | gasto | tarea
  List<EvidenciaModel> _evidencias = const [];

  static const _filters = <(String, String)>[
    ('todas', 'Todas'),
    ('obra', 'Obra'),
    ('gasto', 'Gastos'),
    ('tarea', 'Tareas'),
  ];

  @override
  void initState() {
    super.initState();
    _cargarEvidencias();
  }

  Future<void> _cargarEvidencias() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repository.obtenerEvidencias(
        widget.obra.id,
        entidadTipo: _selectedFilter == 'todas' ? null : _selectedFilter,
      );
      if (!mounted) return;
      setState(() => _evidencias = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _abrirHojaSubida() async {
    final result = await showModalBottomSheet<_UploadRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SubirEvidenciasSheet(
        defaultEntidad: _selectedFilter == 'todas' ? 'obra' : _selectedFilter,
        picker: _picker,
      ),
    );
    if (result == null || result.files.isEmpty || !mounted) return;

    // Abrir visualizador previo para validar/descartar fotos antes de subir
    final validatedFiles = await Navigator.of(context).push<List<XFile>>(
      MaterialPageRoute<List<XFile>>(
        builder: (_) => _PreviewUploadScreen(
          files: result.files,
          entidadTipo: result.entidadTipo,
          titulo: result.titulo ?? '',
        ),
      ),
    );
    if (validatedFiles == null || validatedFiles.isEmpty || !mounted) return;

    setState(() => _uploading = true);
    try {
      await _repository.subirImagenes(
        widget.obra.id,
        validatedFiles,
        entidadTipo: result.entidadTipo,
        titulo: result.titulo,
        descripcion: result.descripcion,
      );
      if (!mounted) return;
      final count = validatedFiles.length;
      _showSnack(
        count == 1
            ? '1 foto subida correctamente.'
            : '$count fotos subidas correctamente.',
      );
      await _cargarEvidencias();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Error al subir imágenes: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _abrirVisor(int initialIndex) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _EvidenciaViewerScreen(
          evidencias: _evidencias,
          initialIndex: initialIndex,
          repository: _repository,
        ),
      ),
    );
    if (changed == true && mounted) {
      await _cargarEvidencias();
    }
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
              'Evidencias',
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
            onPressed: _cargarEvidencias,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploading ? null : _abrirHojaSubida,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        icon: _uploading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.textOnPrimary,
                ),
              )
            : const Icon(Icons.add_a_photo_outlined),
        label: Text(
          _uploading ? 'Subiendo...' : 'Subir fotos',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          if (_uploading)
            const LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          // Filter chips bar
          Container(
            width: double.infinity,
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (value, label) in _filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _selectedFilter == value,
                        onSelected: (_) {
                          if (_selectedFilter == value) return;
                          setState(() => _selectedFilter = value);
                          _cargarEvidencias();
                        },
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.background,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _selectedFilter == value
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
              onRefresh: _cargarEvidencias,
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
                              onPressed: _cargarEvidencias,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        )
                      : _evidencias.isEmpty
                          ? _EmptyEvidenciasView(onUpload: _abrirHojaSubida)
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 6,
                                mainAxisSpacing: 6,
                                childAspectRatio: 1,
                              ),
                              itemCount: _evidencias.length,
                              itemBuilder: (context, index) {
                                final item = _evidencias[index];
                                final imageUrl = ApiConfig.resolveUrl(item.url);
                                return GestureDetector(
                                  onTap: () => _abrirVisor(index),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ColoredBox(
                                          color: AppColors.surface,
                                          child: item.isImage &&
                                                  imageUrl.isNotEmpty
                                              ? Image.network(
                                                  imageUrl,
                                                  fit: BoxFit.cover,
                                                  loadingBuilder: (context,
                                                      child, progress) {
                                                    if (progress == null) {
                                                      return child;
                                                    }
                                                    return const Center(
                                                      child:
                                                          CupertinoActivityIndicator(
                                                        radius: 10,
                                                      ),
                                                    );
                                                  },
                                                  errorBuilder: (_, _, _) =>
                                                      const _BrokenThumb(),
                                                )
                                              : const _BrokenThumb(
                                                  icon: Icons
                                                      .insert_drive_file_outlined,
                                                ),
                                        ),
                                        Positioned(
                                          left: 6,
                                          bottom: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0x99000000),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              item.entidadLabel,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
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

class _BrokenThumb extends StatelessWidget {
  const _BrokenThumb({this.icon = Icons.broken_image_outlined});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFECECF1),
      child: Center(
        child: Icon(icon, color: AppColors.textSecondary, size: 28),
      ),
    );
  }
}

class _EmptyEvidenciasView extends StatelessWidget {
  const _EmptyEvidenciasView({required this.onUpload});

  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    return ListView(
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
              Icons.photo_library_outlined,
              size: 34,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Sin evidencias todavía',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Sube una o varias fotos de avance, comprobantes o incidencias de la obra.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: ElevatedButton.icon(
            onPressed: onUpload,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: const Text(
              'Subir fotos',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

class _UploadRequest {
  const _UploadRequest({
    required this.files,
    required this.entidadTipo,
    this.titulo,
    this.descripcion,
  });

  final List<XFile> files;
  final String entidadTipo;
  final String? titulo;
  final String? descripcion;
}

class _SubirEvidenciasSheet extends StatefulWidget {
  const _SubirEvidenciasSheet({
    required this.defaultEntidad,
    required this.picker,
  });

  final String defaultEntidad;
  final ImagePicker picker;

  @override
  State<_SubirEvidenciasSheet> createState() => _SubirEvidenciasSheetState();
}

class _SubirEvidenciasSheetState extends State<_SubirEvidenciasSheet> {
  final TextEditingController _tituloCtrl = TextEditingController();
  final TextEditingController _descripcionCtrl = TextEditingController();
  late String _entidadTipo;
  bool _picking = false;

  static const _categorias = <(String, String)>[
    ('obra', 'Obra'),
    ('gasto', 'Gasto'),
    ('tarea', 'Tarea'),
  ];

  @override
  void initState() {
    super.initState();
    _entidadTipo = widget.defaultEntidad;
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _descripcionCtrl.dispose();
    super.dispose();
  }

  Future<void> _tomarFoto() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final photo = await widget.picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (photo == null || !mounted) return;
      Navigator.of(context).pop(
        _UploadRequest(
          files: [photo],
          entidadTipo: _entidadTipo,
          titulo: _tituloCtrl.text.trim(),
          descripcion: _descripcionCtrl.text.trim(),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _elegirGaleria() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final images = await widget.picker.pickMultiImage(imageQuality: 85);
      if (images.isEmpty || !mounted) return;
      Navigator.of(context).pop(
        _UploadRequest(
          files: images,
          entidadTipo: _entidadTipo,
          titulo: _tituloCtrl.text.trim(),
          descripcion: _descripcionCtrl.text.trim(),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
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
            'Subir evidencias',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Puedes tomar una foto o elegir varias desde tu galería.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Categoría',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (value, label) in _categorias)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _entidadTipo == value,
                    onSelected: (_) => setState(() => _entidadTipo = value),
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.background,
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _entidadTipo == value
                          ? AppColors.textOnPrimary
                          : AppColors.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _tituloCtrl,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Título (opcional)',
              hintText: 'Ej. Colado de losa nivel 2',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descripcionCtrl,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Descripción (opcional)',
              hintText: 'Ej. Avance del armado de acero en eje B',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 18),
          _UploadOptionTile(
            icon: Icons.camera_alt_outlined,
            title: 'Tomar foto',
            subtitle: 'Abrir cámara para capturar evidencia al momento',
            onTap: _picking ? null : _tomarFoto,
          ),
          const SizedBox(height: 10),
          _UploadOptionTile(
            icon: Icons.photo_library_outlined,
            title: 'Elegir de galería (varias)',
            subtitle: 'Selecciona 1 o más imágenes a la vez',
            onTap: _picking ? null : _elegirGaleria,
          ),
        ],
      ),
    );
  }
}

class _UploadOptionTile extends StatelessWidget {
  const _UploadOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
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

class _PreviewUploadScreen extends StatefulWidget {
  const _PreviewUploadScreen({
    required this.files,
    required this.entidadTipo,
    required this.titulo,
  });

  final List<XFile> files;
  final String entidadTipo;
  final String titulo;

  @override
  State<_PreviewUploadScreen> createState() => _PreviewUploadScreenState();
}

class _PreviewUploadScreenState extends State<_PreviewUploadScreen> {
  late final List<XFile> _items;
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _items = List<XFile>.from(widget.files);
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _descartarActual() {
    if (_items.isEmpty) return;
    setState(() {
      _items.removeAt(_currentIndex);
      if (_currentIndex >= _items.length && _currentIndex > 0) {
        _currentIndex = _items.length - 1;
      }
    });
    if (_items.isEmpty && mounted) {
      Navigator.of(context).pop(<XFile>[]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.length;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          total == 0 ? 'Vista previa' : 'Validar foto ${_currentIndex + 1} / $total',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (total > 0)
            IconButton(
              tooltip: 'Descartar esta foto',
              onPressed: _descartarActual,
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _items.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final file = _items[index];
                return FutureBuilder<Uint8List>(
                  future: file.readAsBytes(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: CupertinoActivityIndicator(
                          radius: 14,
                          color: Colors.white,
                        ),
                      );
                    }
                    final bytes = snapshot.data;
                    if (bytes == null || bytes.isEmpty) {
                      return const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 64,
                        ),
                      );
                    }
                    return InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: Image.memory(bytes, fit: BoxFit.contain),
                    );
                  },
                );
              },
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            decoration: const BoxDecoration(
              color: Color(0xFF161618),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pellizca para hacer zoom y validar nitidez antes de subir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: total == 0
                      ? null
                      : () => Navigator.of(context).pop(_items),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.cloud_upload_outlined, size: 20),
                  label: Text(
                    total == 1 ? 'Subir 1 foto' : 'Subir $total fotos',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EvidenciaViewerScreen extends StatefulWidget {
  const _EvidenciaViewerScreen({
    required this.evidencias,
    required this.initialIndex,
    required this.repository,
  });

  final List<EvidenciaModel> evidencias;
  final int initialIndex;
  final EvidenciasRepository repository;

  @override
  State<_EvidenciaViewerScreen> createState() => _EvidenciaViewerScreenState();
}

class _EvidenciaViewerScreenState extends State<_EvidenciaViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;
  bool _deleting = false;
  bool _anyDeleted = false;
  late final List<EvidenciaModel> _items;

  @override
  void initState() {
    super.initState();
    _items = List<EvidenciaModel>.from(widget.evidencias);
    _currentIndex = widget.initialIndex.clamp(0, _items.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _editarActual() async {
    final current = _items[_currentIndex];
    final tituloCtrl = TextEditingController(text: current.titulo ?? '');
    final descripcionCtrl = TextEditingController(
      text: current.descripcion ?? '',
    );
    String entidad = current.entidadTipo;
    bool saving = false;
    String? error;

    final updated = await showModalBottomSheet<EvidenciaModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottom = MediaQuery.viewInsetsOf(ctx).bottom;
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
                  'Editar evidencia',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final (val, label) in const [
                      ('obra', 'Obra'),
                      ('gasto', 'Gasto'),
                      ('tarea', 'Tarea'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: entidad == val,
                          onSelected: (_) =>
                              setSheetState(() => entidad = val),
                          showCheckmark: false,
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.background,
                          side: BorderSide.none,
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: entidad == val
                                ? AppColors.textOnPrimary
                                : AppColors.textPrimary,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: tituloCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descripcionCtrl,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Descripción',
                    hintText: 'Agrega una nota o detalle sobre esta foto...',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setSheetState(() {
                            saving = true;
                            error = null;
                          });
                          try {
                            final saved =
                                await widget.repository.actualizarEvidencia(
                              current.id,
                              titulo: tituloCtrl.text,
                              descripcion: descripcionCtrl.text,
                              entidadTipo: entidad,
                            );
                            if (!sheetCtx.mounted) return;
                            Navigator.of(sheetCtx).pop(saved);
                          } catch (e) {
                            setSheetState(() {
                              saving = false;
                              error = e.toString();
                            });
                          }
                        },
                  child: saving
                      ? const CupertinoActivityIndicator(
                          color: AppColors.textOnPrimary,
                        )
                      : const Text('Guardar cambios'),
                ),
              ],
            ),
          );
        },
      ),
    );
    tituloCtrl.dispose();
    descripcionCtrl.dispose();

    if (updated == null || !mounted) return;
    setState(() {
      _anyDeleted = true; // Señal para recargar galería al volver.
      _items[_currentIndex] = current.copyWith(
        titulo: updated.titulo,
        descripcion: updated.descripcion,
        entidadTipo: updated.entidadTipo,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Evidencia actualizada.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmarEliminar() async {
    final current = _items[_currentIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Eliminar evidencia'),
        content: const Text(
          '¿Seguro que deseas eliminar esta imagen de la obra?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Eliminar',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await widget.repository.eliminarEvidencia(current.id);
      if (!mounted) return;
      _anyDeleted = true;
      _items.removeAt(_currentIndex);
      if (_items.isEmpty) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _deleting = false;
        if (_currentIndex >= _items.length) {
          _currentIndex = _items.length - 1;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo eliminar: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ev = _items[_currentIndex];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_anyDeleted);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(_anyDeleted),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (ev.titulo != null && ev.titulo!.isNotEmpty)
                    ? ev.titulo!
                    : 'Evidencia ${ev.entidadLabel}',
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
              ),
              Text(
                '${_currentIndex + 1} de ${_items.length}',
                style: const TextStyle(fontSize: 11.5, color: Colors.white60),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Editar descripción',
              onPressed: _deleting ? null : _editarActual,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Eliminar',
              onPressed: _deleting ? null : _confirmarEliminar,
              icon: _deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _items.length,
                onPageChanged: (index) => setState(() => _currentIndex = index),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final imageUrl = ApiConfig.resolveUrl(item.url);
                  return Center(
                    child: item.isImage && imageUrl.isNotEmpty
                        ? InteractiveViewer(
                            minScale: 0.8,
                            maxScale: 4.0,
                            child: Image.network(
                              imageUrl,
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
                            ),
                          )
                        : const Icon(
                            Icons.insert_drive_file_outlined,
                            color: Colors.white54,
                            size: 64,
                          ),
                  );
                },
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              decoration: const BoxDecoration(
                color: Color(0xFF161618),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          ev.entidadLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        ev.tamanoFormateado,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        ev.tipoMime,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11.5,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'v${ev.version}',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _editarActual,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0x18FFFFFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              (ev.descripcion != null &&
                                      ev.descripcion!.trim().isNotEmpty)
                                  ? ev.descripcion!
                                  : 'Sin descripción · toca aquí para agregar una.',
                              style: TextStyle(
                                color: (ev.descripcion != null &&
                                        ev.descripcion!.trim().isNotEmpty)
                                    ? Colors.white
                                    : Colors.white54,
                                fontSize: 13.5,
                                fontStyle: (ev.descripcion != null &&
                                        ev.descripcion!.trim().isNotEmpty)
                                    ? FontStyle.normal
                                    : FontStyle.italic,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: Colors.white60,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (ev.creadoEn.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      ev.creadoEn,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
