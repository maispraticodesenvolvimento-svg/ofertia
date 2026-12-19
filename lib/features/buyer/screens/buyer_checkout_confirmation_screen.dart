import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/models/product.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/shipping_session.dart';
import '../../../core/services/via_cep_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/product_image.dart';
import 'order_screen.dart';

class BuyerCheckoutConfirmationScreen extends StatefulWidget {
  const BuyerCheckoutConfirmationScreen({
    super.key,
    required this.product,
    required this.offer,
    this.api,
  });

  final Product product;
  final Map<String, dynamic> offer;
  final ApiClient? api;

  @override
  State<BuyerCheckoutConfirmationScreen> createState() => _BuyerCheckoutConfirmationScreenState();
}

class _BuyerCheckoutConfirmationScreenState extends State<BuyerCheckoutConfirmationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _api = widget.api ?? ApiClient();
  final _shippingSession = ShippingSession.instance;
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _docCtrl = TextEditingController();

  final _cepCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _numberCtrl = TextEditingController();
  final _compCtrl = TextEditingController();
  final _neighborhoodCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();

  final _numberFocusNode = FocusNode();
  bool _searchingCep = false;
  String? _cepFeedbackMessage;
  bool _cepFeedbackSuccess = false;

  bool _loading = true;
  bool _processing = false;
  bool _loadingShipping = false;
  List<Map<String, dynamic>> _shippingOptions = [];
  String? _selectedShippingServiceId;
  String? _quotedPostalCode;
  String? _shippingError;
  List<Map<String, dynamic>> _paymentMethods = [];
  String? _selectedPaymentMethod;
  String? _paymentMethodsError;

  double get _itemPrice => NumberFormat().tryParse(widget.offer['price']?.toString() ?? '0')?.toDouble() ?? (widget.offer['price'] is num ? (widget.offer['price'] as num).toDouble() : 0.0);
  Map<String, dynamic>? get _selectedShippingOption {
    for (final option in _shippingOptions) {
      if (option['id']?.toString() == _selectedShippingServiceId) return option;
    }
    return null;
  }

  double get _selectedCarrierPrice {
    final value = _selectedShippingOption?['price'];
    return value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
  }

  double get _shippingPrice => widget.offer['freeShipping'] == true ? 0 : _selectedCarrierPrice;
  double get _totalPrice => _itemPrice + _shippingPrice;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPaymentMethods();
  }

  Future<void> _loadPaymentMethods() async {
    if (_paymentMethodsError != null) setState(() => _paymentMethodsError = null);
    try {
      final methods = await _api.getPaymentMethods();
      if (!mounted) return;
      setState(() {
        _paymentMethods = methods;
        _selectedPaymentMethod = methods.firstOrNull?['id']?.toString();
      });
    } catch (_) {
      if (mounted) setState(() => _paymentMethodsError = 'Não foi possível carregar as formas de pagamento.');
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _docCtrl.dispose();
    _cepCtrl.dispose();
    _streetCtrl.dispose();
    _numberCtrl.dispose();
    _compCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _numberFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleCepSearch(String rawValue) async {
    final clean = ViaCepService.cleanCep(rawValue);
    if (clean.length != 8) return;

    setState(() {
      _searchingCep = true;
      _cepFeedbackMessage = null;
    });

    try {
      final address = await ViaCepService.search(clean);
      if (!mounted || clean != ViaCepService.cleanCep(_cepCtrl.text)) return;

      _shippingSession.setResolvedPostalCode(clean, address?.city, address?.state);

      if (address != null) {
        _cepCtrl.text = ViaCepService.formatCep(clean);
        _cepCtrl.selection = TextSelection.collapsed(offset: _cepCtrl.text.length);

        if (address.street.isNotEmpty) _streetCtrl.text = address.street;
        if (address.neighborhood.isNotEmpty) _neighborhoodCtrl.text = address.neighborhood;
        if (address.city.isNotEmpty) _cityCtrl.text = address.city;
        if (address.state.isNotEmpty) _stateCtrl.text = address.state;
        if (address.complement.isNotEmpty && _compCtrl.text.trim().isEmpty) {
          _compCtrl.text = address.complement;
        }

        setState(() {
          _cepFeedbackMessage = 'Endereço localizado com sucesso!';
          _cepFeedbackSuccess = true;
        });

        _numberFocusNode.requestFocus();
      } else {
        setState(() {
          _cepFeedbackMessage = 'CEP não encontrado. Preencha os campos manualmente.';
          _cepFeedbackSuccess = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _cepFeedbackMessage = 'Não foi possível consultar o CEP. Preencha manualmente.';
          _cepFeedbackSuccess = false;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _searchingCep = false);
        final current = ViaCepService.cleanCep(_cepCtrl.text);
        if (current.length == 8 && current != clean) _handleCepSearch(current);
      }
    }
  }

  Future<void> _loadProfile() async {
    try {
      final user = await _api.getProfile();
      _nameCtrl.text = user['name']?.toString() ?? '';
      _phoneCtrl.text = user['phone']?.toString() ?? '';
      _docCtrl.text = user['document']?.toString() ?? '';

      final addr = user['address'];
      if (addr is Map) {
        _shippingSession.syncProfileDestination(
          address: Map<String, dynamic>.from(addr),
          userId: user['uid']?.toString(),
        );
        _cepCtrl.text = addr['cep']?.toString() ?? '';
        _streetCtrl.text = addr['street']?.toString() ?? '';
        _numberCtrl.text = addr['number']?.toString() ?? '';
        _compCtrl.text = addr['complement']?.toString() ?? '';
        _neighborhoodCtrl.text = addr['neighborhood']?.toString() ?? '';
        _cityCtrl.text = addr['city']?.toString() ?? '';
        _stateCtrl.text = addr['state']?.toString() ?? '';
      } else {
        _shippingSession.syncProfileDestination(
          address: <String, dynamic>{'cep': ''},
          userId: user['uid']?.toString(),
        );
      }
    } catch (_) {}
    final selectedCep = _shippingSession.postalCode;
    if (selectedCep != null && selectedCep != ViaCepService.cleanCep(_cepCtrl.text)) {
      _cepCtrl.text = ViaCepService.formatCep(selectedCep);
      _streetCtrl.clear();
      _numberCtrl.clear();
      _compCtrl.clear();
      _neighborhoodCtrl.clear();
      _cityCtrl.clear();
      _stateCtrl.clear();
      await _handleCepSearch(selectedCep);
    }
    if (mounted) {
      setState(() => _loading = false);
      final cached = _shippingSession.offerQuote(widget.product.id, widget.offer['id']?.toString() ?? '');
      final options = (cached?['options'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
      if (options.isNotEmpty) {
        setState(() {
          _shippingOptions = options;
          _quotedPostalCode = ViaCepService.cleanCep(_cepCtrl.text);
          _selectedShippingServiceId = options.first['id']?.toString();
        });
      } else {
        await _calculateShippingQuote();
      }
    }
  }

  Future<void> _calculateShippingQuote() async {
    final postalCode = ViaCepService.cleanCep(_cepCtrl.text);
    if (postalCode.length != 8) {
      if (mounted) {
        setState(() {
          _shippingOptions = [];
          _selectedShippingServiceId = null;
          _quotedPostalCode = null;
          _shippingError = 'Informe um CEP válido para calcular o frete.';
        });
      }
      return;
    }

    setState(() {
      _loadingShipping = true;
      _shippingError = null;
    });
    try {
      final options = await _api.calculateShippingQuote(
        productId: widget.product.id,
        offerId: widget.offer['id']?.toString() ?? '',
        destinationPostalCode: postalCode,
      );
      if (!mounted || postalCode != ViaCepService.cleanCep(_cepCtrl.text)) return;
      setState(() {
        _shippingOptions = options;
        _quotedPostalCode = postalCode;
        if (!options.any((option) => option['id']?.toString() == _selectedShippingServiceId)) {
          _selectedShippingServiceId = options.isEmpty ? null : options.first['id']?.toString();
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _shippingOptions = [];
        _selectedShippingServiceId = null;
        _quotedPostalCode = null;
        _shippingError = error.toString();
      });
    } finally {
      if (mounted) setState(() => _loadingShipping = false);
    }
  }

  Future<void> _confirmAndFinish() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, preencha todos os campos obrigatórios de endereço e dados pessoais.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_selectedPaymentMethod == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escolha uma forma de pagamento.'), backgroundColor: AppColors.error),
      );
      return;
    }

    final postalCode = ViaCepService.cleanCep(_cepCtrl.text);
    if (_quotedPostalCode != postalCode || _selectedShippingOption == null) {
      await _calculateShippingQuote();
      if (!mounted) return;
      if (_quotedPostalCode != postalCode || _selectedShippingOption == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_shippingError ?? 'Selecione uma opção de frete para continuar.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    setState(() => _processing = true);
    try {
      // 1. Salva/Atualiza o perfil e endereço no banco
      final updatedProfile = await _api.updateProfile({
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'document': _docCtrl.text.trim(),
        'address': {
          'cep': _cepCtrl.text.trim(),
          'street': _streetCtrl.text.trim(),
          'number': _numberCtrl.text.trim(),
          'complement': _compCtrl.text.trim(),
          'neighborhood': _neighborhoodCtrl.text.trim(),
          'city': _cityCtrl.text.trim(),
          'state': _stateCtrl.text.trim().toUpperCase(),
        },
      });

      SessionService.instance.updateLocalUser(updatedProfile);
      await SessionService.instance.refresh();

      // 2. Registra o pedido com a oferta e o serviço de frete selecionados.
      final order = await _api.createOrder(
        widget.product.id,
        quantity: 1,
        offerId: widget.offer['id']?.toString(),
        shippingServiceId: _selectedShippingServiceId,
        acceptedShippingPrice: _shippingPrice,
        paymentMethod: _selectedPaymentMethod,
      );

      if (mounted) {
        // 3. O pedido já existe: se a página de pagamento falhar, ele pode ser pago depois.
        final orderId = order['id'].toString();
        final router = GoRouter.of(context);
        String? paymentUrl;
        try {
          paymentUrl = (await _api.startPayment(orderId))['url'] as String?;
        } catch (_) {}
        router.go('/buyer/order/$orderId');
        if (paymentUrl != null) {
          try {
            await openPaymentPage(paymentUrl);
          } catch (_) {}
        }
      }
    } on ApiException catch (e) {
      if (mounted && e.data?['code'] == 'SHIPPING_SERVICE_UNAVAILABLE') {
        final options = (e.data?['options'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
        setState(() {
          _shippingOptions = options;
          _selectedShippingServiceId = null;
          _quotedPostalCode = postalCode;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('O serviço escolhido não está mais disponível. Selecione outra entrega.'),
            backgroundColor: AppColors.error),
        );
      } else if (mounted && e.data?['code'] == 'SHIPPING_PRICE_CHANGED') {
        final options = (e.data?['options'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
        final current = options.where((option) => option['id']?.toString() == _selectedShippingServiceId).firstOrNull;
        if (current != null) {
          setState(() {
            _shippingOptions = options;
            _quotedPostalCode = postalCode;
          });
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('O frete mudou'),
              content: Text('O novo frete é ${_currency.format(_shippingPrice)}. Confirma a compra com este valor?'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirmar valor')),
              ],
            ),
          );
          if (confirmed == true && mounted) {
            setState(() => _processing = false);
            await _confirmAndFinish();
          }
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: AppColors.error),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${e.toString()}'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 900;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 16, vertical: 24),
                children: [
                  // Breadcrumb / Voltar
                  Row(
                    children: [
                      InkWell(
                        // Quem chega pela notificação não tem página anterior na pilha.
                        onTap: () => context.canPop() ? context.pop() : context.go('/buyer/product/${widget.product.id}'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.arrow_back_ios, size: 14, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text('Voltar ao produto', style: GoogleFonts.inter(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text('|', style: TextStyle(color: AppColors.grey300)),
                      const SizedBox(width: 10),
                      Text('Conferência do Pedido', style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Conferência de Dados e Endereço',
                    style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.grey900),
                  ),
                  Text(
                    'Verifique suas informações e endereço de entrega antes de prosseguir para o checkout.',
                    style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600),
                  ),
                  const SizedBox(height: 24),
                  _buildProductContextSection(),
                  const SizedBox(height: 20),

                  if (wide)
                    Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Mantém a largura e a distribuição existentes dos campos.
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildPersonalDataSection(),
                                  const SizedBox(height: 20),
                                  _buildAddressSection(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            const Spacer(flex: 4),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            const Spacer(flex: 6),
                            const SizedBox(width: 24),
                            Expanded(flex: 4, child: _buildOrderSummarySection()),
                          ],
                        ),
                      ],
                    )
                  else
                    Column(
                      children: [
                        _buildPersonalDataSection(),
                        const SizedBox(height: 20),
                        _buildAddressSection(),
                        const SizedBox(height: 24),
                        _buildOrderSummarySection(),
                      ],
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Widget _buildProductContextSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.grey200),
            ),
            clipBehavior: Clip.antiAlias,
            child: ProductImage(
              dataUrl: widget.product.allImages.isNotEmpty ? widget.product.allImages.first : null,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.grey900),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.offer['condition'] ?? 'Novo'} · Vendedor: ${widget.offer['userName'] ?? 'Verificado'}',
                  style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalDataSection() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                '1. Seus Dados Pessoais',
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey900),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Nome completo *', prefixIcon: Icon(Icons.person_outline, size: 18)),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe seu nome completo' : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telefone / WhatsApp *', prefixIcon: Icon(Icons.phone_outlined, size: 18)),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe seu telefone' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _docCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'CPF / CNPJ *', prefixIcon: Icon(Icons.credit_card_outlined, size: 18)),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe seu documento' : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddressSection() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_shipping_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                '2. Endereço de Entrega',
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey900),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _cepCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 9,
                      decoration: InputDecoration(
                        labelText: 'CEP *',
                        hintText: '00000-000',
                        counterText: '',
                        prefixIcon: const Icon(Icons.location_searching, size: 18),
                        suffixIcon: _searchingCep
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.search, size: 20),
                                tooltip: 'Buscar CEP no ViaCEP',
                                onPressed: () => _handleCepSearch(_cepCtrl.text),
                              ),
                      ),
                      onChanged: (val) {
                        final clean = ViaCepService.cleanCep(val);
                        if (clean != _quotedPostalCode) {
                          setState(() {
                            _quotedPostalCode = null;
                            _shippingOptions = [];
                            _selectedShippingServiceId = null;
                            _cityCtrl.clear();
                            _stateCtrl.clear();
                          });
                          _shippingSession.clearDestination();
                        }
                        if (clean.length == 8 && !_searchingCep) {
                          _handleCepSearch(clean);
                        }
                      },
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Informe o CEP';
                        if (ViaCepService.cleanCep(v).length != 8) return 'CEP inválido';
                        return null;
                      },
                    ),
                    if (_cepFeedbackMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 2),
                        child: Text(
                          _cepFeedbackMessage!,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _cepFeedbackSuccess ? AppColors.success : AppColors.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: TextFormField(
                  controller: _neighborhoodCtrl,
                  decoration: const InputDecoration(labelText: 'Bairro *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o bairro' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 7,
                child: TextFormField(
                  controller: _streetCtrl,
                  decoration: const InputDecoration(labelText: 'Rua / Logradouro *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe a rua' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _numberCtrl,
                  focusNode: _numberFocusNode,
                  decoration: const InputDecoration(labelText: 'Número *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Nº' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _compCtrl,
            decoration: const InputDecoration(labelText: 'Complemento (apto, bloco, etc)'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 7,
                child: TextFormField(
                  controller: _cityCtrl,
                  decoration: const InputDecoration(labelText: 'Cidade *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe a cidade' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _stateCtrl,
                  maxLength: 2,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'UF *', counterText: ''),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'UF' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildShippingOptions(),
        ],
      ),
    );
  }

  Widget _buildOrderSummarySection() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey200),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 10, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resumo do Pedido',
            style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.grey900),
          ),
          const SizedBox(height: 16),

          // Seleção da forma de pagamento
          Text('Forma de Pagamento:', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.grey700)),
          const SizedBox(height: 6),
          if (_paymentMethodsError != null)
            Row(children: [
              Expanded(child: Text(_paymentMethodsError!, style: GoogleFonts.inter(fontSize: 12, color: AppColors.error))),
              TextButton(onPressed: _loadPaymentMethods, child: const Text('Tentar novamente')),
            ])
          else if (_paymentMethods.isEmpty)
            const LinearProgressIndicator()
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _paymentMethods.map((method) {
                final id = method['id']?.toString();
                return ChoiceChip(
                  label: Text(method['name']?.toString() ?? ''),
                  selected: _selectedPaymentMethod == id,
                  onSelected: (_) => setState(() => _selectedPaymentMethod = id),
                );
              }).toList(),
            ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 10),

          // Linhas de preço
          _priceLine('Valor da oferta:', _currency.format(_itemPrice)),
          const SizedBox(height: 6),
          _priceLine(
            'Frete:',
            _selectedShippingOption == null
                ? 'Calcule o frete'
                : widget.offer['freeShipping'] == true
                    ? 'Grátis'
                    : _currency.format(_shippingPrice),
            isGreen: widget.offer['freeShipping'] == true,
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total:', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.grey900)),
              Text(
                _selectedShippingOption == null ? '—' : _currency.format(_totalPrice),
                style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w800, color: const Color(0xFF00A650)),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _buildFinishButton(),
        ],
      ),
    );
  }

  Widget _buildShippingOptions() {
    final postalCode = ViaCepService.cleanCep(_cepCtrl.text);
    final quoteMatchesAddress = postalCode.length == 8 && _quotedPostalCode == postalCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Opções de frete',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.grey800),
              ),
            ),
            TextButton.icon(
              onPressed: _loadingShipping ? null : _calculateShippingQuote,
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(_loadingShipping ? 'Calculando…' : 'Recalcular'),
            ),
          ],
        ),
        Text(
          'Entrega para ${_cityCtrl.text.trim().isEmpty || _stateCtrl.text.trim().isEmpty ? 'local não identificado' : '${_cityCtrl.text.trim()} - ${_stateCtrl.text.trim().toUpperCase()}'}',
          style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey500),
        ),
        const SizedBox(height: 6),
        if (_loadingShipping)
          const LinearProgressIndicator()
        else if (_shippingError != null)
          Text(
            _shippingError!,
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.error),
          )
        else if (!quoteMatchesAddress)
          Text(
            postalCode.length == 8
                ? 'O CEP foi alterado. Recalcule para atualizar as opções.'
                : 'Informe um CEP válido para consultar as transportadoras.',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600),
          )
        else if (_shippingOptions.isEmpty)
          Text(
            _shippingError ?? 'Nenhuma opção de frete disponível para este endereço.',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.error),
          )
        else ...[
          if (widget.offer['freeShipping'] == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'O vendedor oferece frete grátis. Selecione uma transportadora.',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.success),
              ),
            ),
          ..._shippingOptions.take(8).map((option) {
            final serviceId = option['id']?.toString() ?? '';
            final company = option['company']?.toString() ?? 'Transportadora';
            final service = option['name']?.toString() ?? 'Entrega';
            final deliveryTime = option['deliveryTime'];
            final deliveryLabel = deliveryTime is num
                ? '${deliveryTime.toInt()} dia(s) úteis'
                : 'Prazo a confirmar';
            final priceLabel = widget.offer['freeShipping'] == true
                ? 'Frete grátis'
                : _currency.format(option['price'] is num ? option['price'] : 0);
            return RadioListTile<String>(
              value: serviceId,
              groupValue: _selectedShippingServiceId,
              onChanged: (value) => setState(() => _selectedShippingServiceId = value),
              activeColor: AppColors.primary,
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                '$company · $service',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              subtitle: Text('$deliveryLabel · $priceLabel'),
            );
          }),
        ],
      ],
    );
  }

  Widget _priceLine(String label, String value, {bool isGreen = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600)),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isGreen ? const Color(0xFF00A650) : AppColors.grey800,
          ),
        ),
      ],
    );
  }

  Widget _buildFinishButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton(
        onPressed: _processing ? null : _confirmAndFinish,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF00A650),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: _processing
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline, size: 18),
                  const SizedBox(width: 8),
                  Text('Ir para o pagamento', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700)),
                ],
              ),
      ),
    );
  }
}

