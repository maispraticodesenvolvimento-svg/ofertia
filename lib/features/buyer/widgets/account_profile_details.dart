import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/reputation.dart';

/// Dados pessoais e endereço do usuário, com a opção de atualizar.
class AccountProfileDetails extends StatelessWidget {
  const AccountProfileDetails({super.key, required this.avatar, required this.onChangePhoto, required this.onEdit, this.api});

  final Widget avatar;
  final VoidCallback onChangePhoto;
  final VoidCallback onEdit;
  final ApiClient? api;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SessionService.instance,
      builder: (context, _) {
        final session = SessionService.instance;
        final user = session.currentUser ?? const <String, dynamic>{};
        final address = session.address ?? const <String, dynamic>{};
        final complete = session.isProfileComplete;

        return Container(
          padding: const EdgeInsets.all(24),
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
                  avatar,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.grey900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          complete ? 'Cadastro completo' : 'Cadastro incompleto',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: complete ? const Color(0xFF00803E) : const Color(0xFFB45309),
                          ),
                        ),
                        if (user['uid'] != null)
                          MyReputation(key: ValueKey(user['uid']), uid: '${user['uid']}', api: api),
                      ],
                    ),
                  ),
                  TextButton(onPressed: onChangePhoto, child: const Text('Alterar foto')),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Atualizar dados'),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Divider(height: 1, color: AppColors.grey200),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _section('Dados pessoais', [
                      ('Nome completo', user['name']),
                      ('E-mail', user['email']),
                      ('Telefone / WhatsApp', user['phone']),
                      ('CPF / CNPJ', user['document']),
                    ]),
                  ),
                  const SizedBox(width: 40),
                  Expanded(
                    child: _section('Endereço', [
                      ('CEP', address['cep']),
                      ('Rua e número', _join([address['street'], address['number']], ', ')),
                      ('Complemento', address['complement']),
                      ('Bairro', address['neighborhood']),
                      ('Cidade / UF', _join([address['city'], address['state']], ' - ')),
                    ]),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _join(List<Object?> parts, String separator) =>
      parts.map((part) => part?.toString().trim() ?? '').where((part) => part.isNotEmpty).join(separator);

  Widget _section(String title, List<(String, Object?)> fields) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.grey900),
          ),
          const SizedBox(height: 8),
          for (final (label, value) in fields) _field(label, value?.toString().trim() ?? ''),
        ],
      );

  Widget _field(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey500)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SelectableText(
                value.isEmpty ? 'Não informado' : value,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: value.isEmpty ? FontWeight.w400 : FontWeight.w600,
                  color: value.isEmpty ? AppColors.grey500 : AppColors.grey900,
                ),
              ),
            ),
          ],
        ),
      );
}
