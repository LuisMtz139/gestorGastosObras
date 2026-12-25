import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../models/obra_model.dart';

/// Tarjeta de analítica con selector entre gráfica de dona (presupuesto global)
/// y comparativa en barras por obra.
class ObrasChartCard extends StatefulWidget {
  const ObrasChartCard({
    super.key,
    required this.obras,
    required this.onTapObra,
  });

  final List<ObraModel> obras;
  final ValueChanged<ObraModel> onTapObra;

  @override
  State<ObrasChartCard> createState() => _ObrasChartCardState();
}

class _ObrasChartCardState extends State<ObrasChartCard> {
  int _selectedTab = 0; // 0 = Presupuesto (dona), 1 = Por obra (barras)

  @override
  Widget build(BuildContext context) {
    final obrasFin = widget.obras.where((o) => o.puedeVerGastos).toList();
    if (obrasFin.isEmpty) return const SizedBox.shrink();

    final totalPresupuesto =
        obrasFin.fold<double>(0, (acc, o) => acc + o.presupuestoAsignado);
    final totalGastado =
        obrasFin.fold<double>(0, (acc, o) => acc + o.totalGastado);
    final totalDisponible = totalPresupuesto - totalGastado;
    final totalGastosCount =
        obrasFin.fold<int>(0, (acc, o) => acc + o.totalGastos);
    final ratio = totalPresupuesto > 0
        ? (totalGastado / totalPresupuesto).clamp(0.0, 1.0)
        : 0.0;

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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resumen de ejecución',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Seguimiento financiero de tus obras',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _SegmentedSwitch(
                selectedIndex: _selectedTab,
                labels: const ['Global', 'Por obra'],
                onChanged: (idx) => setState(() => _selectedTab = idx),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _selectedTab == 0
                ? _BudgetDonutView(
                    key: const ValueKey('donut'),
                    ratio: ratio,
                    totalGastado: totalGastado,
                    totalDisponible: totalDisponible,
                    totalGastosCount: totalGastosCount,
                  )
                : _ObrasBarsView(
                    key: const ValueKey('bars'),
                    obras: obrasFin,
                    onTapObra: widget.onTapObra,
                  ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedSwitch extends StatelessWidget {
  const _SegmentedSwitch({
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
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

class _BudgetDonutView extends StatelessWidget {
  const _BudgetDonutView({
    super.key,
    required this.ratio,
    required this.totalGastado,
    required this.totalDisponible,
    required this.totalGastosCount,
  });

  final double ratio;
  final double totalGastado;
  final double totalDisponible;
  final int totalGastosCount;

  @override
  Widget build(BuildContext context) {
    final activeColor = _progressColor(ratio);
    final pctText = ratio < 0.01 && totalGastado > 0
        ? '${(ratio * 100).toStringAsFixed(1)}%'
        : '${(ratio * 100).toStringAsFixed(ratio >= 0.1 ? 0 : 1)}%';

    return Row(
      children: [
        SizedBox(
          width: 118,
          height: 118,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: ratio),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, child) {
              return CustomPaint(
                painter: _DonutRingPainter(
                  progress: animatedValue,
                  activeColor: activeColor,
                  trackColor: const Color(0xFFECECF1),
                ),
                child: child,
              );
            },
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    pctText,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const Text(
                    'ejercido',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LegendRow(
                color: activeColor,
                label: 'Ejercido',
                value: formatMoney(totalGastado),
              ),
              const SizedBox(height: 12),
              _LegendRow(
                color: const Color(0xFFE0E0E8),
                label: 'Disponible',
                value: formatMoney(totalDisponible),
                valueColor:
                    totalDisponible < 0 ? AppColors.error : AppColors.textPrimary,
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.receipt_long_rounded,
                      size: 14,
                      color: AppColors.iconMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      totalGastosCount == 1
                          ? '1 movimiento registrado'
                          : '$totalGastosCount movimientos registrados',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
    this.valueColor = AppColors.textPrimary,
  });

  final Color color;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ObrasBarsView extends StatelessWidget {
  const _ObrasBarsView({
    super.key,
    required this.obras,
    required this.onTapObra,
  });

  final List<ObraModel> obras;
  final ValueChanged<ObraModel> onTapObra;

  @override
  Widget build(BuildContext context) {
    final maxPresupuesto = obras.fold<double>(
      0,
      (acc, o) => math.max(acc, math.max(o.presupuestoAsignado, o.totalGastado)),
    );

    return Column(
      children: [
        for (var i = 0; i < obras.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _ObraBarRow(
            obra: obras[i],
            maxValue: maxPresupuesto > 0 ? maxPresupuesto : 1,
            onTap: () => onTapObra(obras[i]),
          ),
        ],
      ],
    );
  }
}

class _ObraBarRow extends StatelessWidget {
  const _ObraBarRow({
    required this.obra,
    required this.maxValue,
    required this.onTap,
  });

  final ObraModel obra;
  final double maxValue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final budgetFraction = (obra.presupuestoAsignado / maxValue).clamp(0.0, 1.0);
    final spentFraction = (obra.totalGastado / maxValue).clamp(0.0, 1.0);
    final color = _progressColor(obra.porcentajeEjercido);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    obra.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_compactMoney(obra.totalGastado)} / ${_compactMoney(obra.presupuestoAsignado)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, constraints) {
                final fullW = constraints.maxWidth;
                final budgetW = fullW * budgetFraction;
                final spentW =
                    obra.totalGastado > 0 ? math.max(6.0, fullW * spentFraction) : 0.0;

                return Stack(
                  children: [
                    Container(
                      height: 10,
                      width: fullW,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    Container(
                      height: 10,
                      width: budgetW,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0E0E8),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutCubic,
                      height: 10,
                      width: spentW.clamp(0.0, fullW),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutRingPainter extends CustomPainter {
  _DonutRingPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final sweep = (2 * math.pi) * math.max(progress, 0.025).clamp(0.0, 1.0);
    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = activeColor
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweep, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _DonutRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}

Color _progressColor(double ratio) {
  if (ratio >= 0.95) return AppColors.error;
  if (ratio >= 0.80) return const Color(0xFFD97706);
  return AppColors.primary;
}

String _compactMoney(double amount) {
  final abs = amount.abs();
  final sign = amount < 0 ? '-' : '';
  if (abs >= 1000000) {
    final val = abs / 1000000;
    return '$sign\$${val.toStringAsFixed(val >= 10 ? 1 : 2)}M';
  }
  if (abs >= 1000) {
    final val = abs / 1000;
    return '$sign\$${val.toStringAsFixed(val >= 100 ? 0 : 1)}K';
  }
  return formatMoney(amount);
}
