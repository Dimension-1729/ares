import 'package:flutter/foundation.dart';

import 'free_models_adapters.dart';
import 'free_models_models.dart';

@immutable
class FreeModelsDiffOutcome {
  const FreeModelsDiffOutcome({
    required this.nextBaseline,
    required this.events,
  });

  final ProviderCatalogBaseline nextBaseline;
  final List<FreeModelAlertEvent> events;
}

/// Pure, deterministic diff engine and confirmation state machine for one
/// canonical provider within one [MonitorScopeIdentity].
abstract final class FreeModelsDiffEngine {
  /// Minimum elapsed time between two independent complete polls required to
  /// confirm a catalog removal (prevents a double-fetch on the same manual tap
  /// from clearing the 2-strike safeguard).
  static const Duration defaultRemovalSeparation = Duration(minutes: 5);

  static FreeModelsDiffOutcome applyFetch({
    required String scopeKey,
    required String canonicalProvider,
    required String sourceUrl,
    required ProviderCatalogBaseline? previousBaseline,
    required CatalogAdapterFetchResult fetchResult,
    required List<FreeModelAssignment> providerAssignments,
    required AssignmentCoverage coverage,
    DateTime? nowUtc,
    Duration minRemovalSeparation = defaultRemovalSeparation,
  }) {
    final now = (nowUtc ?? fetchResult.fetchedAtUtc ?? DateTime.now()).toUtc();
    final capturedAt = coverage.capturedAtUtc;
    final assignmentsFresh =
        coverage.isAuthoritativeForAlerts &&
        (capturedAt == null ||
            (!capturedAt.isAfter(now) &&
                now.difference(capturedAt) <= const Duration(minutes: 5)));
    final allocationDecisionComplete =
        assignmentsFresh &&
        coverage.mainChecked &&
        coverage.fallbackChecked &&
        coverage.auxiliaryChecked &&
        coverage.botsChecked &&
        coverage.sessionOverridesChecked;
    final prevRecords =
        previousBaseline?.records ?? const <String, TrackedFreeModelRecord>{};
    final seeded = previousBaseline?.hasSeededBaseline == true;

    // Incomplete, error, rate-limit, auth-error, or truncated fetches NEVER
    // trigger removals or paid transitions. Keep the last known valid baseline.
    if (!fetchResult.isComplete) {
      return FreeModelsDiffOutcome(
        nextBaseline: ProviderCatalogBaseline(
          canonicalProvider: canonicalProvider,
          sourceUrl: sourceUrl,
          hasSeededBaseline: seeded,
          records: prevRecords,
          lastAttemptAtUtc: now,
          lastSuccessfulCheckAtUtc: previousBaseline?.lastSuccessfulCheckAtUtc,
          lastStatus: fetchResult.status,
          lastError: fetchResult.errorMessage,
          isStale: seeded,
        ),
        events: const [],
      );
    }

    final currentById = <String, FreeModelEntry>{
      for (final entry in fetchResult.entries) entry.modelId: entry,
    };
    final currentFree = <String, FreeModelEntry>{
      for (final entry in fetchResult.entries)
        if (entry.price.isFree && !entry.isExplicitRetired)
          entry.modelId: entry,
    };

    // Initial seed (first setup, cleared cache, or re-enable without baseline):
    // record every currently free model silently without spamming alerts.
    if (!seeded) {
      final seededRecords = <String, TrackedFreeModelRecord>{
        for (final entry in currentFree.values)
          entry.modelId: TrackedFreeModelRecord(
            entry: entry,
            status: FreeModelStatus.available,
            generation: 1,
            firstSeenFreeAtUtc: now,
            lastSeenFreeAtUtc: now,
          ),
      };
      return FreeModelsDiffOutcome(
        nextBaseline: ProviderCatalogBaseline(
          canonicalProvider: canonicalProvider,
          sourceUrl: sourceUrl,
          hasSeededBaseline: true,
          records: Map.unmodifiable(seededRecords),
          lastAttemptAtUtc: now,
          lastSuccessfulCheckAtUtc: now,
          lastStatus: CatalogFetchStatus.complete,
        ),
        events: const [],
      );
    }

    final nextRecords = <String, TrackedFreeModelRecord>{};
    final events = <FreeModelAlertEvent>[];

    // Map active prior records (and their explicit aliases) so an identity
    // rename does not cause a false removal + duplicate new-model alert.
    final activePriorById = <String, TrackedFreeModelRecord>{
      for (final r in prevRecords.values)
        if (r.status == FreeModelStatus.available ||
            r.status == FreeModelStatus.newFree)
          r.entry.modelId: r,
    };
    final matchedPriorIds = <String>{};

    TrackedFreeModelRecord? matchRenameAlias(FreeModelEntry current) {
      final aliases = current.explicitIdentityAliases;
      for (final prior in activePriorById.values) {
        final priorId = prior.entry.modelId;
        if (matchedPriorIds.contains(priorId)) continue;
        // Only treat as rename if the prior id itself is absent from currentFree.
        if (currentFree.containsKey(priorId)) continue;
        final priorAliases = prior.entry.explicitIdentityAliases;
        if (aliases.any(priorAliases.contains)) {
          return prior;
        }
      }
      return null;
    }

    // 1. Process all currently free models.
    for (final entry in currentFree.values) {
      final exactPrev = prevRecords[entry.modelId];
      if (exactPrev != null) {
        matchedPriorIds.add(entry.modelId);
        if (exactPrev.status == FreeModelStatus.removed ||
            exactPrev.status == FreeModelStatus.noLongerFree) {
          // Republished / re-added as free: new generation!
          final nextGen = exactPrev.generation + 1;
          final rec = TrackedFreeModelRecord(
            entry: entry,
            status: FreeModelStatus.newFree,
            generation: nextGen,
            firstSeenFreeAtUtc: now,
            lastSeenFreeAtUtc: now,
          );
          nextRecords[entry.modelId] = rec;
          events.add(
            FreeModelAlertEvent(
              type: FreeModelAlertType.newFree,
              scopeKey: scopeKey,
              canonicalProvider: canonicalProvider,
              modelId: entry.modelId,
              generation: nextGen,
              entry: entry,
            ),
          );
        } else {
          // Still free (transition any previous `newFree` back to `available`
          // on the next poll so `New` badge reflects new since last check).
          nextRecords[entry.modelId] = exactPrev.copyWith(
            entry: entry,
            status: FreeModelStatus.available,
            lastSeenFreeAtUtc: now,
            missingStrikes: 0,
            clearLastMissingCheckAt: true,
            clearRemovedOrPaidAt: true,
          );
        }
        continue;
      }

      final renamedFrom = matchRenameAlias(entry);
      if (renamedFrom != null) {
        matchedPriorIds.add(renamedFrom.entry.modelId);
        nextRecords[entry.modelId] = renamedFrom.copyWith(
          entry: entry,
          status: FreeModelStatus.available,
          lastSeenFreeAtUtc: now,
          missingStrikes: 0,
          clearLastMissingCheckAt: true,
          clearRemovedOrPaidAt: true,
        );
        continue;
      }

      // Brand-new free model (or previously paid model that just became free).
      final rec = TrackedFreeModelRecord(
        entry: entry,
        status: FreeModelStatus.newFree,
        generation: 1,
        firstSeenFreeAtUtc: now,
        lastSeenFreeAtUtc: now,
      );
      nextRecords[entry.modelId] = rec;
      events.add(
        FreeModelAlertEvent(
          type: FreeModelAlertType.newFree,
          scopeKey: scopeKey,
          canonicalProvider: canonicalProvider,
          modelId: entry.modelId,
          generation: 1,
          entry: entry,
        ),
      );
    }

    // Helper: matching authoritative assignments for a model (exact ID or
    // explicit canonical alias when unambiguous).
    List<FreeModelAssignment> assignmentsFor(FreeModelEntry entry) {
      final ids = entry.explicitIdentityAliases;
      return [
        for (final a in providerAssignments)
          if (a.canonicalProvider.toLowerCase() ==
                  canonicalProvider.toLowerCase() &&
              (a.modelId.trim() == entry.modelId.trim() ||
                  ids.contains(a.modelId.trim())))
            a,
      ];
    }

    // 2. Process prior records no longer present in `currentFree`.
    for (final prev in prevRecords.values) {
      final id = prev.entry.modelId;
      if (matchedPriorIds.contains(id) || nextRecords.containsKey(id)) {
        continue;
      }

      final assigned = assignmentsFor(prev.entry);

      // Keep terminal identity tombstones: dropping an old generation would
      // reuse its event ID when the provider republishes the model much later.
      if (prev.status == FreeModelStatus.removed ||
          prev.status == FreeModelStatus.noLongerFree) {
        final currentEntry = currentById[id];
        final proofStillCurrent = prev.status == FreeModelStatus.removed
            ? currentEntry == null || currentEntry.isExplicitRetired
            : currentEntry != null &&
                  currentEntry.price.isPaid &&
                  !currentEntry.isExplicitRetired;
        final canDeliver =
            prev.unavailableAlertPending &&
            proofStillCurrent &&
            assignmentsFresh &&
            assigned.isNotEmpty;
        if (canDeliver) {
          events.add(
            FreeModelAlertEvent(
              type: prev.status == FreeModelStatus.removed
                  ? FreeModelAlertType.assignedRemoved
                  : FreeModelAlertType.assignedBecamePaid,
              scopeKey: scopeKey,
              canonicalProvider: canonicalProvider,
              modelId: id,
              generation: prev.generation,
              entry: currentEntry ?? prev.entry,
              assignments: List.unmodifiable(assigned),
            ),
          );
        }
        nextRecords[id] = prev.copyWith(
          unavailableAlertPending:
              prev.unavailableAlertPending &&
              !canDeliver &&
              !(allocationDecisionComplete && assigned.isEmpty),
        );
        continue;
      }

      final currentEntry = currentById[id];
      if (currentEntry != null && !currentEntry.isExplicitRetired) {
        if (currentEntry.price.isPaid) {
          // Confirmed zero -> paid transition with fresh accurate price proof.
          nextRecords[id] = prev.copyWith(
            entry: currentEntry,
            status: FreeModelStatus.noLongerFree,
            unavailableAlertPending:
                !(assignmentsFresh && assigned.isNotEmpty) &&
                !allocationDecisionComplete,
            missingStrikes: 0,
            clearLastMissingCheckAt: true,
            removedOrPaidAtUtc: now,
          );
          if (assignmentsFresh && assigned.isNotEmpty) {
            events.add(
              FreeModelAlertEvent(
                type: FreeModelAlertType.assignedBecamePaid,
                scopeKey: scopeKey,
                canonicalProvider: canonicalProvider,
                modelId: id,
                generation: prev.generation,
                entry: currentEntry,
                assignments: List.unmodifiable(assigned),
              ),
            );
          }
          continue;
        }

        if (currentEntry.price.classification ==
                FreeModelPriceClassification.dynamicOrUnknown ||
            currentEntry.price.classification ==
                FreeModelPriceClassification.subscriptionOnly) {
          // Unknown/dynamic (`-1`) or subscription price change is NOT proven
          // paid and NOT confirmed removed; preserve record cautiously without
          // false paid/removed alert.
          nextRecords[id] = prev.copyWith(entry: currentEntry);
          continue;
        }
      }

      // Absent from current catalog (or marked explicitly retired):
      final explicitRetired = currentEntry?.isExplicitRetired == true;
      var strikes = prev.missingStrikes;
      DateTime? strikeAnchor = prev.lastMissingCheckAtUtc;
      if (explicitRetired) {
        strikes = 2;
        strikeAnchor ??= now;
      } else if (strikeAnchor == null) {
        strikes = 1;
        strikeAnchor = now;
      } else if (now.difference(strikeAnchor) >= minRemovalSeparation) {
        strikes = prev.missingStrikes + 1;
        strikeAnchor = now;
      }

      if (strikes >= 2) {
        nextRecords[id] = prev.copyWith(
          status: FreeModelStatus.removed,
          unavailableAlertPending:
              !(assignmentsFresh && assigned.isNotEmpty) &&
              !allocationDecisionComplete,
          missingStrikes: strikes,
          lastMissingCheckAtUtc: strikeAnchor,
          removedOrPaidAtUtc: now,
        );
        if (assignmentsFresh && assigned.isNotEmpty) {
          events.add(
            FreeModelAlertEvent(
              type: FreeModelAlertType.assignedRemoved,
              scopeKey: scopeKey,
              canonicalProvider: canonicalProvider,
              modelId: id,
              generation: prev.generation,
              entry: prev.entry,
              assignments: List.unmodifiable(assigned),
            ),
          );
        }
      } else {
        // Only 1 strike (or same-window manual double tap): retain active
        // status while awaiting second independent separated poll.
        nextRecords[id] = prev.copyWith(
          missingStrikes: strikes,
          lastMissingCheckAtUtc: strikeAnchor,
        );
      }
    }

    return FreeModelsDiffOutcome(
      nextBaseline: ProviderCatalogBaseline(
        canonicalProvider: canonicalProvider,
        sourceUrl: sourceUrl,
        hasSeededBaseline: true,
        records: Map.unmodifiable(nextRecords),
        lastAttemptAtUtc: now,
        lastSuccessfulCheckAtUtc: now,
        lastStatus: CatalogFetchStatus.complete,
      ),
      events: List.unmodifiable(events),
    );
  }
}
