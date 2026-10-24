import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/l10n.dart';
import '../../data/models/customer.dart';
import '../../logic/customers_cubit.dart';
import '../home/home_shell.dart';
import '../widgets/feedback.dart';
import '../widgets/labels.dart';
import 'customer_form_page.dart';
import 'customer_page.dart';

class CustomersPage extends StatelessWidget {
  const CustomersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CustomersCubit>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabCustomers)),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addCustomer,
        child: const Icon(Icons.person_add_alt_1),
        onPressed: () async {
          final created = await Navigator.of(context).push<Customer>(
            MaterialPageRoute(builder: (_) => CustomerFormPage(business: context.business)),
          );
          if (created != null) cubit.load();
        },
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.searchCustomers),
              onChanged: cubit.search,
            ),
          ),
          Expanded(
            child: BlocBuilder<CustomersCubit, CustomersState>(
              builder: (context, state) => AsyncBody(
                loading: state.loading,
                error: state.error,
                hasData: state.customers.isNotEmpty,
                onRetry: cubit.load,
                child: state.customers.isEmpty && !state.loading
                    ? AppStates.emptyState(
                        message: l10n.customersEmpty,
                        subtitle: state.query.isEmpty ? l10n.customersEmptyHint : null,
                        icon: Icons.people_outline,
                        context: context,
                      )
                    : RefreshIndicator(
                        onRefresh: cubit.load,
                        child: ListView.separated(
                          padding: const EdgeInsets.only(bottom: 96),
                          itemCount: state.customers.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final c = state.customers[i];
                            return ListTile(
                              leading: CircleAvatar(child: Text(c.fullName.characters.first.toUpperCase())),
                              title: Text(c.fullName),
                              subtitle: Text(c.phone ?? c.email ?? '', textDirection: TextDirection.ltr, textAlign: TextAlign.start),
                              trailing: Icon(channelIcon(c.reminderChannel), size: 20, color: Theme.of(context).hintColor),
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => CustomerPage(business: context.business, customer: c)),
                                );
                                cubit.load();
                              },
                            );
                          },
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
