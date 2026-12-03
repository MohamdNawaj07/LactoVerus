/// Enum for supply chain actors
enum SupplyChainActor {
  manufacturer,
  distributor,
  vendor,
}

extension SupplyChainActorExtension on SupplyChainActor {
  String get displayName {
    switch (this) {
      case SupplyChainActor.manufacturer:
        return 'Manufacturer';
      case SupplyChainActor.distributor:
        return 'Distributor';
      case SupplyChainActor.vendor:
        return 'Local Vendor';
    }
  }

  String get fieldPrefix {
    switch (this) {
      case SupplyChainActor.manufacturer:
        return 'manufacturer';
      case SupplyChainActor.distributor:
        return 'distributor';
      case SupplyChainActor.vendor:
        return 'vendor';
    }
  }
}

/// Enum for order status stages
enum OrderStatusStage {
  pending,      // Initial state - awaiting manufacturer
  assigned,     // Manufacturer assigned
  dispatched,   // Dispatched from manufacturer
  in_transit,   // In transit via distributor
  delivered,    // Delivered to vendor location
  received,     // Received by vendor
  verified,     // Verified by vendor
  completed,    // Final completion
  cancelled,    // Cancelled
}

extension OrderStatusStageExtension on OrderStatusStage {
  String get displayName {
    switch (this) {
      case OrderStatusStage.pending:
        return 'Pending';
      case OrderStatusStage.assigned:
        return 'Assigned';
      case OrderStatusStage.dispatched:
        return 'Dispatched';
      case OrderStatusStage.in_transit:
        return 'In Transit';
      case OrderStatusStage.delivered:
        return 'Delivered';
      case OrderStatusStage.received:
        return 'Received';
      case OrderStatusStage.verified:
        return 'Verified';
      case OrderStatusStage.completed:
        return 'Completed';
      case OrderStatusStage.cancelled:
        return 'Cancelled';
    }
  }

  String get icon {
    switch (this) {
      case OrderStatusStage.pending:
        return '⏳';
      case OrderStatusStage.assigned:
        return '📦';
      case OrderStatusStage.dispatched:
        return '📤';
      case OrderStatusStage.in_transit:
        return '🚚';
      case OrderStatusStage.delivered:
        return '🏪';
      case OrderStatusStage.received:
        return '✅';
      case OrderStatusStage.verified:
        return '✔️';
      case OrderStatusStage.completed:
        return '🎉';
      case OrderStatusStage.cancelled:
        return '❌';
    }
  }

  String get dbValue {
    return toString().split('.').last;
  }
}

/// Helper class for supply chain status management
class SupplyChainStatusHelper {
  /// Get the field name for status storage in Firestore for a given actor
  static String getStatusFieldName(SupplyChainActor actor) {
    return '${actor.fieldPrefix}_status';
  }

  /// Get the field name for status date storage
  static String getStatusDateFieldName(SupplyChainActor actor) {
    return '${actor.fieldPrefix}_status_date';
  }

  /// Determine the next possible status from current status
  static List<OrderStatusStage> getNextPossibleStatuses(
    OrderStatusStage currentStatus,
    SupplyChainActor actor,
  ) {
    switch (currentStatus) {
      case OrderStatusStage.pending:
        if (actor == SupplyChainActor.manufacturer) {
          return [OrderStatusStage.assigned];
        }
        return [];

      case OrderStatusStage.assigned:
        if (actor == SupplyChainActor.manufacturer) {
          return [OrderStatusStage.dispatched];
        }
        return [];

      case OrderStatusStage.dispatched:
        if (actor == SupplyChainActor.manufacturer) {
          return [OrderStatusStage.in_transit];
        }
        if (actor == SupplyChainActor.distributor) {
          return [OrderStatusStage.in_transit];
        }
        return [];

      case OrderStatusStage.in_transit:
        if (actor == SupplyChainActor.distributor) {
          return [OrderStatusStage.delivered];
        }
        return [];

      case OrderStatusStage.delivered:
        if (actor == SupplyChainActor.vendor) {
          return [
            OrderStatusStage.received,
            OrderStatusStage.verified,
            OrderStatusStage.completed
          ];
        }
        return [];

      case OrderStatusStage.received:
        if (actor == SupplyChainActor.vendor) {
          return [OrderStatusStage.verified, OrderStatusStage.completed];
        }
        return [];

      case OrderStatusStage.verified:
        if (actor == SupplyChainActor.vendor) {
          return [OrderStatusStage.completed];
        }
        return [];

      case OrderStatusStage.completed:
      case OrderStatusStage.cancelled:
        return [];
    }
  }

  /// Get overall order status from individual actor statuses
  static OrderStatusStage getOverallStatus(
    String? manufacturerStatus,
    String? distributorStatus,
    String? vendorStatus,
  ) {
    // If vendor has completed, overall is completed
    if (vendorStatus == 'completed' || vendorStatus == 'verified') {
      return OrderStatusStage.completed;
    }

    // If vendor has received, overall is delivered
    if (vendorStatus == 'received') {
      return OrderStatusStage.delivered;
    }

    // If distributor is in transit or has delivered, overall is in transit
    if (distributorStatus == 'in_transit' || distributorStatus == 'delivered') {
      return OrderStatusStage.in_transit;
    }

    // If manufacturer has dispatched, status depends on distributor
    if (manufacturerStatus == 'dispatched') {
      return OrderStatusStage.dispatched;
    }

    // If manufacturer has assigned, status is assigned
    if (manufacturerStatus == 'assigned') {
      return OrderStatusStage.assigned;
    }

    return OrderStatusStage.pending;
  }

  /// Check if status progression is valid
  static bool isValidStatusTransition(
    OrderStatusStage from,
    OrderStatusStage to,
    SupplyChainActor actor,
  ) {
    final possibleNext = getNextPossibleStatuses(from, actor);
    return possibleNext.contains(to);
  }
}
