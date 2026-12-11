import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'session_service.dart';
import 'via_cep_service.dart';
import '../models/product.dart';

class ShippingSession extends ChangeNotifier {
  ShippingSession._();
  static final ShippingSession instance = ShippingSession._();

  String? postalCode;
  String? city;
  String? state;
  String? locationError;
  final Map<String, Map<String, dynamic>> _quotes = {};
  final Map<String, DateTime> _expiresAt = {};
  final Map<String, String> _cacheSignatures = {};
  final Map<String, Future<void>> _pending = {};
  final Set<String> _loading = {};
  final Map<String, String> _errors = {};
  final Map<String, String> _offerSignatures = {};
  int _revision = 0;
  String? _destinationUserId;
  String? _profilePostalCode;
  bool _temporaryDestination = false;

  String? get locationLabel => city != null && city!.isNotEmpty && state != null && state!.isNotEmpty
      ? '$city - $state'
      : null;

  bool loading(String productId) => _loading.contains(productId);
  String? error(String productId) => _errors[productId];
  Map<String, dynamic>? offerQuote(String productId, String offerId) {
    final key = '$productId:${postalCode ?? ''}';
    if (_expiresAt[key]?.isBefore(DateTime.now()) == true ||
        _cacheSignatures[key] != _offerSignatures[productId]) return null;
    return _quotes[key]?[offerId] as Map<String, dynamic>?;
  }

  void syncProfileDestination({Map<String, dynamic>? address, String? userId}) {
    final session = SessionService.instance;
    final uid = userId ?? session.currentUser?['uid']?.toString();
    final addr = address ?? session.address;
    final cep = ViaCepService.cleanCep(addr?['cep']?.toString() ?? '');
    final accountChanged = uid != _destinationUserId;
    final profileChanged = cep != _profilePostalCode;
    _destinationUserId = uid;
    _profilePostalCode = cep.length == 8 ? cep : null;

    if (!accountChanged && (_temporaryDestination || (!profileChanged && postalCode != null))) return;
    if (cep.length != 8) {
      if (!accountChanged) return;
      clearDestination();
      _temporaryDestination = false;
      return;
    }

    _temporaryDestination = false;
    postalCode = cep;
    city = addr?['city']?.toString();
    state = addr?['state']?.toString().toUpperCase();
    locationError = null;
    _errors.clear();
    _loading.clear();
    final revision = ++_revision;
    notifyListeners();
    if (locationLabel == null) _resolveLocation(cep, revision);
  }

  Future<void> setPostalCode(String value) async {
    final cep = ViaCepService.cleanCep(value);
    if (cep.length != 8) throw const FormatException('Digite um CEP com 8 números.');
    if (cep == postalCode) {
      _temporaryDestination = true;
      if (locationLabel == null) await _resolveLocation(cep, ++_revision);
      return;
    }
    _temporaryDestination = true;
    postalCode = cep;
    city = null;
    state = null;
    locationError = null;
    _errors.clear();
    _loading.clear();
    final revision = ++_revision;
    notifyListeners();
    await _resolveLocation(cep, revision);
  }

  void setResolvedPostalCode(String value, String? resolvedCity, String? resolvedState) {
    final cep = ViaCepService.cleanCep(value);
    if (cep.length != 8) return;
    if (postalCode != cep) ++_revision;
    _temporaryDestination = true;
    postalCode = cep;
    city = resolvedCity;
    state = resolvedState;
    locationError = locationLabel == null ? 'Local de entrega não identificado.' : null;
    _loading.clear();
    _errors.clear();
    notifyListeners();
  }

  void clearDestination() {
    ++_revision;
    _temporaryDestination = true;
    postalCode = null;
    city = null;
    state = null;
    locationError = null;
    _loading.clear();
    notifyListeners();
  }

  Future<void> _resolveLocation(String cep, int revision) async {
    final address = await ViaCepService.search(cep);
    if (revision != _revision || postalCode != cep) return;
    city = address?.city;
    state = address?.state;
    locationError = locationLabel == null ? 'Local de entrega não identificado.' : null;
    notifyListeners();
  }

  Future<void> quoteProduct(String productId) async {
    final cep = postalCode;
    if (cep == null) return;
    final key = '$productId:$cep';
    if (_expiresAt[key]?.isAfter(DateTime.now()) == true &&
        _cacheSignatures[key] == _offerSignatures[productId]) return;
    if (_pending[key] != null) return _pending[key];
    final revision = _revision;
    _loading.add(productId);
    _errors.remove(productId);
    notifyListeners();
    final task = () async {
      try {
        final items = await ApiClient().quoteProductShipping(productId, cep);
        if (revision != _revision || postalCode != cep) return;
        _quotes[key] = {for (final item in items) item['offerId'].toString(): item};
        _expiresAt[key] = DateTime.now().add(const Duration(minutes: 15));
        _cacheSignatures[key] = _offerSignatures[productId] ?? '';
      } catch (_) {
        if (revision == _revision && postalCode == cep) {
          _errors[productId] = 'Não foi possível calcular o frete. Tente novamente.';
        }
      } finally {
        _pending.remove(key);
        if (revision == _revision) {
          _loading.remove(productId);
          notifyListeners();
        }
      }
    }();
    _pending[key] = task;
    return task;
  }

  Future<void> syncOffers(Product product, List<Map<String, dynamic>> offers) async {
    final productId = product.id;
    final signature = [product.width, product.height, product.length, product.weight,
      ...offers.map((offer) => [
      offer['id'], offer['updatedAt'], offer['price'], offer['freeShipping'], offer['status'],
    ].join(':'))].join('|');
    if (_offerSignatures[productId] != signature) {
      _offerSignatures[productId] = signature;
      final key = '$productId:${postalCode ?? ''}';
      if (_pending[key] != null) await _pending[key];
      _quotes.remove(key);
      _expiresAt.remove(key);
      _cacheSignatures.remove(key);
    }
    if (offers.isNotEmpty) await quoteProduct(productId);
  }

  Future<void> retryProduct(String productId) async {
    final key = '$productId:${postalCode ?? ''}';
    _quotes.remove(key);
    _expiresAt.remove(key);
    _cacheSignatures.remove(key);
    await quoteProduct(productId);
  }
}
