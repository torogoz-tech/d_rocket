/// 2.0.0 — multi-tenant sync isolation.
///
/// A [TenantId] is a string that identifies
/// the tenant. Each tenant has its own
/// sync state (watermark, queue, etc.). The
/// same [SyncProvider] can serve multiple
/// tenants; the [MultiTenantSyncProvider]
/// wraps it and routes requests by tenant.
library;

import '../identity/identity_logout_registration.dart';
import '../identity/identity_session_manager.dart';
import 'tenant_id.dart';

/// A map of `TenantId -> value`. The
/// [MultiTenantSyncStateStore] wraps a
/// single-tenant [SyncStateStore] and
/// dispatches by tenant.
class MultiTenantSyncStateStore<S> {
  /// Creates a [MultiTenantSyncStateStore]
  /// that uses [factory] to create a new
  /// [S] for each tenant.
  MultiTenantSyncStateStore(
    S Function(TenantId) factory, {
    IdentitySessionManager? identity,
  }) : _factory = factory {
    _identityRegistration = identity?.registerLogoutHandler(clear);
  }

  final S Function(TenantId) _factory;
  IdentityLogoutRegistration? _identityRegistration;
  final Map<TenantId, S> _stores = <TenantId, S>{};

  /// The store for [tenant], creating it if
  /// it doesn't exist yet.
  S storeFor(TenantId tenant) {
    return _stores.putIfAbsent(tenant, () => _factory(tenant));
  }

  /// The number of tenants currently
  /// tracked.
  int get tenantCount => _stores.length;

  /// Removes all tenant-scoped state, including state retained in memory.
  ///
  /// This must be called on logout or account switching when the values may
  /// contain user or tenant data. Pass an [IdentitySessionManager] to the
  /// constructor to register this cleanup automatically.
  void clear() => _stores.clear();

  /// Unregisters the identity callback and clears all tenant state.
  Future<void> dispose() async {
    _identityRegistration?.dispose();
    _identityRegistration = null;
    clear();
  }
}
