import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Status step in the order tracking timeline
class StatusStep {
  final String status;
  final String label;
  final String icon;
  final DateTime? completedAt;
  final String actor; // 'manufacturer', 'distributor', 'vendor'

  StatusStep({
    required this.status,
    required this.label,
    required this.icon,
    this.completedAt,
    required this.actor,
  });

  bool get isCompleted => completedAt != null;
}

/// Widget to display order status progression through supply chain
class OrderStatusTracker extends StatelessWidget {
  final List<StatusStep> steps;
  final String currentStatus;
  final double height;

  const OrderStatusTracker({
    Key? key,
    required this.steps,
    required this.currentStatus,
    this.height = 120,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Supply Chain Status',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: steps.length,
            separatorBuilder: (context, index) => _buildConnector(
              steps[index].isCompleted,
              index < steps.length - 1 && steps[index + 1].isCompleted,
            ),
            itemBuilder: (context, index) {
              final step = steps[index];
              final isActive = step.status == currentStatus;
              final isCompleted = step.isCompleted;

              return _buildStatusStep(
                step: step,
                isActive: isActive,
                isCompleted: isCompleted,
                context: context,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildConnector(bool fromCompleted, bool toCompleted) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 40),
      child: Container(
        width: 24,
        height: 2,
        color: fromCompleted && toCompleted ? Colors.green : Colors.grey[300],
      ),
    );
  }

  Widget _buildStatusStep({
    required StatusStep step,
    required bool isActive,
    required bool isCompleted,
    required BuildContext context,
  }) {
    final color = isCompleted ? Colors.green : isActive ? Colors.blue : Colors.grey[400]!;

    return SizedBox(
      width: 100,
      child: Tooltip(
        message: '${step.label}\n${step.actor.toUpperCase()}${step.completedAt != null ? '\n${_formatDate(step.completedAt!)}' : ''}',
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.2),
                border: Border.all(
                  color: color,
                  width: isActive ? 2 : 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  step.icon,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              step.label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              step.actor,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 8,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}';
  }
}

/// Vertical status timeline (for detailed view)
class VerticalStatusTimeline extends StatelessWidget {
  final List<StatusStep> steps;

  const VerticalStatusTimeline({
    Key? key,
    required this.steps,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        steps.length,
        (index) {
          final step = steps[index];
          final isLast = index == steps.length - 1;
          final isCompleted = step.isCompleted;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isCompleted ? Colors.green : Colors.grey[300],
                          border: Border.all(
                            color: isCompleted ? Colors.green : Colors.grey[400]!,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            step.icon,
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      ),
                      if (!isLast)
                        Container(
                          width: 2,
                          height: 50,
                          color: isCompleted ? Colors.green : Colors.grey[300],
                        ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.label,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isCompleted ? Colors.black : Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'By ${step.actor.toUpperCase()}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: Colors.grey[600],
                                ),
                              ),
                              if (step.isCompleted)
                                Text(
                                  _formatDateTime(step.completedAt!),
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    color: Colors.green,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (!isLast) const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }

  String _formatDateTime(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
