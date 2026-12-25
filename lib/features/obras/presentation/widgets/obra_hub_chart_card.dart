import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../models/obra_model.dart';

/// Paleta sobria y contrastada para categorías de gasto.
const List<Color> _categoryPalette = [
  Color(0xFF111111),
  Color(0xFF2563EB),
  Color(0xFF059669),
  Color(0xFFD97706),
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
  Color(0xFF0891B2),
  Color(0xFF65A30D),
];

/// Tarjeta de analítica para el detalle de una obra específica:
/// - Categorías de gasto (gráfica de dona multi-segmento)
/// - Estado de tareas (barra segmentada + KPIs)
class ObraHubChartCard extends StatefulWidget {
  const ObraHubChartCard({
    super.key,
    required this.showFinancials,
    required this.porCategoria,
    required this.tareasResumen,
    required this.totalGastado,
  });

  final bool showFinancials;
  final List<CategoriaResumenModel> porCategoria;
  final TareasResumenModel tareasResumen;
  final double totalGastado;

  @override
  State<ObraHubChartCard> createState() => _ObraHubChartCardState();
}

class _ObraHubChartCardState extends State<ObraHubChartCard> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.showFinancials && widget.porCategoria.isNotEmpty ? 0 : 1;
  }

  @override
  Widget build(BuildContext context) {
    final hasCategories = widget.showFinancials && widget.porCategoria.isNotEmpty;
    final hasTasks = widget.tareasResumen.total > 0;

    if (!hasCategories && !hasTasks) return const SizedBox.shrink();

    final effectiveTab = !hasCategories
        ? 1
        : (!hasTasks ? 0 : _selectedTab);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAEAEF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      effectiveTab == 0
                          ? 'Gastos por categoría'
                          : 'Estado de tareas',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      effectiveTab == 0
                          ? 'Distribución del presupuesto ejercido'
                          : 'Avance físico de las actividades',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasCategories && hasTasks)
                _HubSegmentedSwitch(
                  selectedIndex: effectiveTab,
                  labels: const ['Gastos', 'Tareas'],
                  onChanged: (idx) => setState(() => _selectedTab = idx),
                ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: effectiveTab == 0
                ? _CategoriasDonutView(
                    key: const ValueKey('cat_donut'),
                    categorias: widget.porCategoria,
                    totalGastado: widget.totalGastado,
                  )
                : _TareasResumenView(
                    key: const ValueKey('tareas_res'),
                    resumen: widget.tareasResumen,
                  ),
          ),
        ],
      ),
    );
  }
}

class _HubSegmentedSwitch extends StatelessWidget {
  const _HubSegmentedSwitch({
    required this.selectedIndex,
    required this.labels,
    required this.onChanged,
  });

  final int selectedIndex;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: i == selectedIndex
                      ? AppColors.surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: i == selectedIndex
                      ? const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: i == selectedIndex
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: i == selectedIndex
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoriasDonutView extends StatelessWidget {
  const _CategoriasDonutView({
    super.key,
    required this.categorias,
    required this.totalGastado,
  });

  final List<CategoriaResumenModel> categorias;
  final double totalGastado;

  @override
  Widget build(BuildContext context) {
    final sorted = [...categorias]..sort((a, b) => b.total.compareTo(a.total));
    final sum = sorted.fold<double>(0, (acc, c) => acc + c.total);
    final denominator = sum > 0 ? sum : (totalGastado > 0 ? totalGastado : 1.0);

    final segments = <_DonutSegment>[
      for (var i = 0; i < sorted.length; i++)
        _DonutSegment(
          value: sorted[i].total,
          color: _categoryPalette[i % _categoryPalette.length],
        ),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 116,
          height: 116,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, anim, child) {
              return CustomPaint(
                painter: _MultiDonutPainter(
                  segments: segments,
                  total: denominator,
                  sweepFactor: anim,
                ),
                child: child,
              );
            },
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${sorted.length}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.6,
                    ),
                  ),
                  Text(
                    sorted.length == 1 ? 'categoría' : 'categorías',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < sorted.length && i < 5; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _CatLegendItem(
                  color: _categoryPalette[i % _categoryPalette.length],
                  name: sorted[i].categoriaNombre,
                  amount: formatMoney(sorted[i].total),
                  pct: ((sorted[i].total / denominator) * 100)
                      .toStringAsFixed(0),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CatLegendItem extends StatelessWidget {
  const _CatLegendItem({
    required this.color,
    required this.name,
    required this.amount,
    required this.pct,
  });

  final Color color;
  final String name;
  final String amount;
  final String pct;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              amount,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              '$pct%',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TareasResumenView extends StatelessWidget {
  const _TareasResumenView({
    super.key,
    required this.resumen,
  });

  final TareasResumenModel resumen;

  @override
  Widget build(BuildContext context) {
    final total = resumen.total > 0 ? resumen.total : 1;
    final avanceRatio = (resumen.avancePromedio / 100).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${resumen.avancePromedio.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'avance promedio',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${resumen.total} ${resumen.total == 1 ? "tarea" : "tareas"}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Barra segmentada por estatus de tarea
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                if (resumen.completadas > 0)
                  Expanded(
                    flex: resumen.completadas,
                    child: Container(color: AppColors.success),
                  ),
                if (resumen.enProceso > 0)
                  Expanded(
                    flex: resumen.enProceso,
                    child: Container(color: const Color(0xFF2563EB)),
                  ),
                if (resumen.pendientes > 0)
                  Expanded(
                    flex: resumen.pendientes,
                    child: Container(color: const Color(0xFFD1D1D6)),
                  ),
                if (resumen.bloqueadas > 0)
                  Expanded(
                    flex: resumen.bloqueadas,
                    child: Container(color: AppColors.error),
                  ),
                if (resumen.total == 0 && avanceRatio == 0)
                  Expanded(
                    child: Container(color: const Color(0xFFECECF1)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _TaskStatPill(
                label: 'Listas',
                count: resumen.completadas,
                total: total,
                color: AppColors.success,
                bgColor: const Color(0xFFECFDF3),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TaskStatPill(
                label: 'En curso',
                count: resumen.enProceso,
                total: total,
                color: const Color(0xFF2563EB),
                bgColor: const Color(0xFFEEF4FF),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TaskStatPill(
                label: 'Pend.',
                count: resumen.pendientes,
                total: total,
                color: const Color(0xFF475467),
                bgColor: const Color(0xFFF2F4F7),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TaskStatPill(
                label: 'Bloq.',
                count: resumen.bloqueadas,
                total: total,
                color: AppColors.error,
                bgColor: const Color(0xFFFEF3F2),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TaskStatPill extends StatelessWidget {
  const _TaskStatPill({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final int count;
  final int total;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutSegment {
  const _DonutSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

class _MultiDonutPainter extends CustomPainter {
  _MultiDonutPainter({
    required this.segments,
    required this.total,
    required this.sweepFactor,
  });

  final List<_DonutSegment> segments;
  final double total;
  final double sweepFactor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 14.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = const Color(0xFFECECF1);
    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0 || segments.isEmpty) return;

    const gap = 0.04;
    var startAngle = -math.pi / 2;
    final totalSweep = 2 * math.pi * sweepFactor;

    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final fraction = (seg.value / total).clamp(0.0, 1.0);
      final rawSweep = fraction * totalSweep;
      final drawSweep = segments.length > 1
          ? math.max(0.0, rawSweep - gap)
          : rawSweep;
      if (drawSweep <= 0) continue;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = seg.color
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, drawSweep, false, paint);
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MultiDonutPainter oldDelegate) {
    return oldDelegate.sweepFactor != sweepFactor ||
        oldDelegate.total != total ||
        oldDelegate.segments.length != segments.length;
  }
}
